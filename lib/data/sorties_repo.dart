import 'base_locale.dart';

int _n(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);

/// Un produit sorti (vendu) pendant la période, avec ses quantités et montants.
class LigneSortie {
  LigneSortie({required this.nom, required this.quantite, required this.chiffre, required this.cout});
  final String nom;
  final int quantite;
  final int chiffre; // prix de vente × quantité
  final int cout; // prix d'achat × quantité
  int get marge => chiffre - cout;
}

/// Un ticket (vente validée) de la période.
class TicketSortie {
  TicketSortie({required this.numero, required this.date, required this.total});
  final String numero;
  final DateTime date;
  final int total;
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

  Future<List<LigneSortie>> produits(DateTime debut, DateTime fin) async {
    final lignes = await db.getAll(
      'SELECT pr.name, pr.brand, pr.variant_label, SUM(i.quantity) AS qte, '
      'SUM(i.quantity * i.unit_price) AS ca, SUM(i.quantity * i.cost_price) AS cout '
      'FROM sale_items i JOIN sales s ON s.id = i.sale_id JOIN products pr ON pr.id = i.product_id '
      'WHERE $_filtre GROUP BY i.product_id ORDER BY qte DESC, pr.name',
      _params(debut, fin),
    );
    return [
      for (final l in lignes)
        LigneSortie(
          nom: [l['name'], l['brand'], l['variant_label']]
              .where((x) => x != null && '$x'.trim().isNotEmpty)
              .join(' · '),
          quantite: _n(l['qte']),
          chiffre: _n(l['ca']),
          cout: _n(l['cout']),
        ),
    ];
  }

  Future<List<TicketSortie>> tickets(DateTime debut, DateTime fin) async {
    final lignes = await db.getAll(
      'SELECT s.ticket_number, s.created_at, s.total FROM sales s WHERE $_filtre ORDER BY s.created_at',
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
