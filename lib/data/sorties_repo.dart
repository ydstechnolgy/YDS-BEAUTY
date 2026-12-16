import 'base_locale.dart';

int _n(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);

/// Un produit sorti pendant la période : ventes moins retours, montants après remises.
class LigneSortie {
  LigneSortie({required this.nom, required this.quantite, required this.chiffre, required this.cout});
  final String nom;
  final int quantite;
  final int chiffre; // montant réellement encaissé pour ce produit, retours déduits
  final int cout; // prix d'achat des produits sortis, retours remis en stock déduits
  int get marge => chiffre - cout;
}

/// Un ticket (vente validée) de la période.
class TicketSortie {
  TicketSortie({required this.numero, required this.date, required this.total});
  final String numero;
  final DateTime date;
  final int total;
}

class _Acc {
  _Acc(this.nom, this.qte, this.ca, this.cout);
  final String nom;
  int qte;
  int ca;
  int cout;
}

class SortiesRepo {
  SortiesRepo({required this.boutiqueId});
  final String boutiqueId;

  static const _filtre = "s.shop_id = ? AND s.status = 'completed' "
      'AND julianday(s.created_at) >= julianday(?) AND julianday(s.created_at) < julianday(?)';

  /// [debut] et [fin] sont des jours inclus.
  List<Object?> _params(DateTime debut, DateTime fin) {
    final de = DateTime(debut.year, debut.month, debut.day).toUtc().toIso8601String();
    final a = DateTime(fin.year, fin.month, fin.day).add(const Duration(days: 1)).toUtc().toIso8601String();
    return [boutiqueId, de, a];
  }

  static String _nom(Map<String, Object?> l) => [l['name'], l['brand'], l['variant_label']]
      .where((x) => x != null && '$x'.trim().isNotEmpty)
      .join(' · ');

  Future<List<LigneSortie>> produits(DateTime debut, DateTime fin) async {
    final p = _params(debut, fin);

    // Ventes : prix × quantité, ramené au montant réellement payé (après remise du ticket).
    final vendus = await db.getAll(
      'SELECT i.product_id AS pid, pr.name, pr.brand, pr.variant_label, SUM(i.quantity) AS qte, '
      'CAST(ROUND(SUM((i.quantity * i.unit_price - i.discount) * '
      '(CASE WHEN s.subtotal > 0 THEN s.total * 1.0 / s.subtotal ELSE 1 END))) AS INTEGER) AS ca, '
      'SUM(i.quantity * i.cost_price) AS cout '
      'FROM sale_items i JOIN sales s ON s.id = i.sale_id JOIN products pr ON pr.id = i.product_id '
      'WHERE $_filtre GROUP BY i.product_id',
      p,
    );

    // Retours faits sur les ventes de la période : quantités et montants remboursés déduits.
    final rendus = await db.getAll(
      'SELECT ri.product_id AS pid, SUM(ri.quantity) AS qte, SUM(ri.quantity * ri.unit_refund) AS ca, '
      'SUM(CASE WHEN ri.restocked = 1 THEN ri.quantity * ri.cost_price ELSE 0 END) AS cout '
      'FROM sale_return_items ri JOIN sale_returns r ON r.id = ri.return_id JOIN sales s ON s.id = r.sale_id '
      'WHERE $_filtre GROUP BY ri.product_id',
      p,
    );

    final acc = <String, _Acc>{};
    for (final l in vendus) {
      acc['${l['pid']}'] = _Acc(_nom(l), _n(l['qte']), _n(l['ca']), _n(l['cout']));
    }
    for (final l in rendus) {
      final a = acc['${l['pid']}'];
      if (a == null) continue;
      a.qte -= _n(l['qte']);
      a.ca -= _n(l['ca']);
      a.cout -= _n(l['cout']);
    }

    final liste = [
      for (final a in acc.values)
        if (a.qte != 0) LigneSortie(nom: a.nom, quantite: a.qte, chiffre: a.ca, cout: a.cout),
    ]..sort((x, y) => y.quantite.compareTo(x.quantite));
    return liste;
  }

  Future<List<TicketSortie>> tickets(DateTime debut, DateTime fin) async {
    final lignes = await db.getAll(
      'SELECT s.ticket_number, s.created_at, '
      '(s.total - (SELECT COALESCE(SUM(r.refund_amount), 0) FROM sale_returns r WHERE r.sale_id = s.id)) AS total '
      'FROM sales s WHERE $_filtre ORDER BY s.created_at',
      _params(debut, fin),
    );
    return [
      for (final l in lignes)
        TicketSortie(
          numero: '${l['ticket_number'] ?? ''}',
          date: (DateTime.tryParse('${l['created_at']}') ?? DateTime.now()).toLocal(),
          total: _n(l['total']),
        ),
    ];
  }
}
