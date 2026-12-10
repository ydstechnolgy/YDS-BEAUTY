import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/sorties_repo.dart';
import '../utils/format.dart';

String _txt(String s) => s.replaceAll(' ', ' ').replaceAll('—', '-');

String _heure(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// PDF des produits sortis sur une période, avec la liste des tickets.
/// Les colonnes de coût d'achat et de marge ne sont ajoutées que si [peutVoirCouts].
Future<Uint8List> sortiesPdf({
  required String boutique,
  required DateTime debut,
  required DateTime fin,
  required List<LigneSortie> produits,
  required List<TicketSortie> tickets,
  required bool peutVoirCouts,
}) async {
  final doc = pw.Document(title: 'Produits sortis', author: boutique);
  final periode = debut == fin ? dateCourte(debut) : 'du ${dateCourte(debut)} au ${dateCourte(fin)}';
  final gras = pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold);
  final normal = const pw.TextStyle(fontSize: 9);
  final petit = pw.TextStyle(fontSize: 8, color: PdfColors.grey700);

  final qteTotal = produits.fold(0, (s, l) => s + l.quantite);
  final caTotal = produits.fold(0, (s, l) => s + l.chiffre);
  final coutTotal = produits.fold(0, (s, l) => s + l.cout);
  final totalTickets = tickets.fold(0, (s, t) => s + t.total);

  pw.Widget cellule(String t, {bool droite = false, bool entete = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 4),
        child: pw.Text(
          _txt(t),
          style: entete ? gras : normal,
          textAlign: droite ? pw.TextAlign.right : pw.TextAlign.left,
        ),
      );

  final lignesProduits = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: PdfColors.grey200),
      children: [
        cellule('Produit', entete: true),
        cellule('Quantité', droite: true, entete: true),
        cellule('Chiffre d\'affaires', droite: true, entete: true),
        if (peutVoirCouts) cellule('Coût d\'achat', droite: true, entete: true),
        if (peutVoirCouts) cellule('Marge', droite: true, entete: true),
      ],
    ),
    for (final l in produits)
      pw.TableRow(children: [
        cellule(l.nom),
        cellule('${l.quantite}', droite: true),
        cellule(fcfa(l.chiffre), droite: true),
        if (peutVoirCouts) cellule(fcfa(l.cout), droite: true),
        if (peutVoirCouts) cellule(fcfa(l.marge), droite: true),
      ]),
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: PdfColors.grey100),
      children: [
        cellule('Total', entete: true),
        cellule('$qteTotal', droite: true, entete: true),
        cellule(fcfa(caTotal), droite: true, entete: true),
        if (peutVoirCouts) cellule(fcfa(coutTotal), droite: true, entete: true),
        if (peutVoirCouts) cellule(fcfa(caTotal - coutTotal), droite: true, entete: true),
      ],
    ),
  ];

  final lignesTickets = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: PdfColors.grey200),
      children: [
        cellule('Ticket', entete: true),
        cellule('Date et heure', entete: true),
        cellule('Total', droite: true, entete: true),
      ],
    ),
    for (final t in tickets)
      pw.TableRow(children: [
        cellule(t.numero),
        cellule('${dateCourte(t.date)} à ${_heure(t.date)}'),
        cellule(fcfa(t.total), droite: true),
      ]),
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: PdfColors.grey100),
      children: [
        cellule('Total', entete: true),
        cellule('${tickets.length} ticket(s)', entete: true),
        cellule(fcfa(totalTickets), droite: true, entete: true),
      ],
    ),
  ];

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(14 * PdfPageFormat.mm),
      build: (_) => [
        pw.Text(_txt(boutique), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 2),
        pw.Text(_txt('Produits sortis · $periode'), style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 2),
        pw.Text(_txt('Édité le ${dateCourte(DateTime.now())} à ${_heure(DateTime.now())}'), style: petit),
        pw.SizedBox(height: 14),
        pw.Text('Produits sortis', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        if (produits.isEmpty)
          pw.Text('Aucune sortie sur cette période.', style: normal)
        else
          pw.Table(
            border: const pw.TableBorder(bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.5)),
            columnWidths: {
              0: const pw.FlexColumnWidth(4),
              1: const pw.FlexColumnWidth(1.2),
              2: const pw.FlexColumnWidth(2),
              if (peutVoirCouts) 3: const pw.FlexColumnWidth(2),
              if (peutVoirCouts) 4: const pw.FlexColumnWidth(2),
            },
            children: lignesProduits,
          ),
        pw.SizedBox(height: 16),
        pw.Text('Tickets de la période', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        if (tickets.isEmpty)
          pw.Text('Aucun ticket sur cette période.', style: normal)
        else
          pw.Table(
            border: const pw.TableBorder(bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.5)),
            columnWidths: {
              0: const pw.FlexColumnWidth(2),
              1: const pw.FlexColumnWidth(3),
              2: const pw.FlexColumnWidth(2),
            },
            children: lignesTickets,
          ),
      ],
    ),
  );

  return doc.save();
}
