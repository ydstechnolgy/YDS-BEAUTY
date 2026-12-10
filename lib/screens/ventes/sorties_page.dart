import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../data/produits_repo.dart';
import '../../data/sorties_repo.dart';
import '../../services/erreurs.dart';
import '../../services/membre.dart';
import '../../services/sorties_pdf.dart';
import '../../theme/nacrea_theme.dart';
import '../../utils/format.dart';
import '../../utils/periode.dart';

/// Produits sortis (vendus) sur une période, avec téléchargement en PDF.
/// Les coûts d'achat et la marge ne s'affichent que si la patronne l'a autorisé.
class SortiesPage extends StatefulWidget {
  const SortiesPage({super.key, required this.membre, required this.boutique});
  final Membre membre;
  final Boutique boutique;

  @override
  State<SortiesPage> createState() => _SortiesPageState();
}

class _SortiesPageState extends State<SortiesPage> {
  late final _repo = SortiesRepo(boutiqueId: widget.boutique.id);
  Periode _periode = Periode.aujourdhui;
  bool _personnalisee = false;
  DateTime? _debutPerso;
  DateTime? _finPerso;

  bool _chargement = true;
  List<LigneSortie> _produits = [];
  List<TicketSortie> _tickets = [];

  bool get _couts => widget.membre.peutVoirCouts;

  (DateTime, DateTime) get _bornes {
    if (_personnalisee && _debutPerso != null && _finPerso != null) return (_debutPerso!, _finPerso!);
    return _periode.bornes;
  }

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    setState(() => _chargement = true);
    try {
      final (debut, fin) = _bornes;
      final produits = await _repo.produits(debut, fin);
      final tickets = await _repo.tickets(debut, fin);
      if (!mounted) return;
      setState(() {
        _produits = produits;
        _tickets = tickets;
        _chargement = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _chargement = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(messageErreur(e))));
    }
  }

  Future<void> _choisirPeriode(Periode p) async {
    setState(() {
      _periode = p;
      _personnalisee = false;
    });
    await _charger();
  }

  Future<void> _choisirDates() async {
    final maintenant = DateTime.now();
    final choix = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(maintenant.year, maintenant.month, maintenant.day),
      initialDateRange: _debutPerso != null && _finPerso != null
          ? DateTimeRange(start: _debutPerso!, end: _finPerso!)
          : null,
      helpText: 'Choisir la période',
      saveText: 'Valider',
    );
    if (choix == null) return;
    setState(() {
      _debutPerso = choix.start;
      _finPerso = choix.end;
      _personnalisee = true;
    });
    await _charger();
  }

  Future<void> _telecharger() async {
    try {
      final (debut, fin) = _bornes;
      final octets = await sortiesPdf(
        boutique: widget.boutique.nom,
        debut: debut,
        fin: fin,
        produits: _produits,
        tickets: _tickets,
        peutVoirCouts: _couts,
      );
      final nom = debut == fin
          ? 'produits-sortis-${debut.year}-${debut.month.toString().padLeft(2, '0')}-${debut.day.toString().padLeft(2, '0')}.pdf'
          : 'produits-sortis-${debut.year}-${debut.month.toString().padLeft(2, '0')}-${debut.day.toString().padLeft(2, '0')}-au-${fin.year}-${fin.month.toString().padLeft(2, '0')}-${fin.day.toString().padLeft(2, '0')}.pdf';
      await Printing.sharePdf(bytes: octets, filename: nom);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(messageErreur(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final (debut, fin) = _bornes;
    final libellePeriode = debut == fin ? dateCourte(debut) : 'du ${dateCourte(debut)} au ${dateCourte(fin)}';
    final qteTotal = _produits.fold(0, (s, l) => s + l.quantite);
    final caTotal = _produits.fold(0, (s, l) => s + l.chiffre);
    final coutTotal = _produits.fold(0, (s, l) => s + l.cout);

    return Scaffold(
      appBar: AppBar(title: const Text('Produits sortis')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in Periode.values)
                ChoiceChip(
                  label: Text(p.libelle),
                  selected: !_personnalisee && _periode == p,
                  onSelected: (_) => _choisirPeriode(p),
                ),
              ChoiceChip(
                label: const Text('Choisir les dates'),
                selected: _personnalisee,
                onSelected: (_) => _choisirDates(),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(libellePeriode, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
          const SizedBox(height: 12),
          if (_chargement)
            const Center(child: CircularProgressIndicator())
          else ...[
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _Chiffre(titre: 'Produits vendus', valeur: '$qteTotal'),
                _Chiffre(titre: 'Chiffre d\'affaires', valeur: fcfa(caTotal)),
                _Chiffre(titre: 'Tickets', valeur: '${_tickets.length}'),
                if (_couts) _Chiffre(titre: 'Marge', valeur: fcfa(caTotal - coutTotal)),
              ],
            ),
            const SizedBox(height: 20),
            if (_produits.isEmpty)
              Text('Aucune sortie sur cette période.', style: TextStyle(color: NacreaColors.gris))
            else
              for (final l in _produits)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(flex: 5, child: Text(l.nom)),
                      Expanded(flex: 1, child: Text('${l.quantite}', textAlign: TextAlign.right)),
                      Expanded(flex: 2, child: Text(fcfa(l.chiffre), textAlign: TextAlign.right)),
                      if (_couts) Expanded(flex: 2, child: Text(fcfa(l.marge), textAlign: TextAlign.right)),
                    ],
                  ),
                ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _telecharger,
              icon: const Icon(Icons.download_outlined),
              label: const Text('Télécharger en PDF'),
            ),
          ],
        ],
      ),
    );
  }
}

class _Chiffre extends StatelessWidget {
  const _Chiffre({required this.titre, required this.valeur});
  final String titre;
  final String valeur;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 180,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: NacreaColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: NacreaColors.bordure),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titre, style: TextStyle(color: NacreaColors.gris, fontSize: 13)),
          const SizedBox(height: 6),
          Text(valeur, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
