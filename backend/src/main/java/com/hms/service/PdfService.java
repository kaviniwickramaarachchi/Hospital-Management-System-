package com.hms.service;

import com.hms.config.HmsProperties;
import com.hms.domain.*;
import lombok.RequiredArgsConstructor;
import org.openpdf.text.*;
import org.openpdf.text.pdf.PdfPCell;
import org.openpdf.text.pdf.PdfPTable;
import org.openpdf.text.pdf.PdfWriter;
import org.springframework.stereotype.Service;

import java.awt.Color;
import java.io.ByteArrayOutputStream;
import java.math.BigDecimal;
import java.time.format.DateTimeFormatter;
import java.util.List;
import java.util.Map;

/** Invoices, receipts and lab reports as PDF (A4). */
@Service
@RequiredArgsConstructor
public class PdfService {
    private static final Color BRAND = new Color(0, 105, 120);
    private static final DateTimeFormatter DT = DateTimeFormatter.ofPattern("dd MMM yyyy, HH:mm");
    private static final DateTimeFormatter D = DateTimeFormatter.ofPattern("dd MMM yyyy");
    private final HmsProperties props;
    private final LabResults labResults;
    private final com.hms.repo.UserRepo users;

    private final Font title = new Font(Font.HELVETICA, 16, Font.BOLD, BRAND);
    private final Font h = new Font(Font.HELVETICA, 11, Font.BOLD);
    private final Font n = new Font(Font.HELVETICA, 10);
    private final Font small = new Font(Font.HELVETICA, 8, Font.NORMAL, Color.GRAY);
    private final Font th = new Font(Font.HELVETICA, 10, Font.BOLD, Color.WHITE);

    public byte[] invoice(Invoice inv, List<Payment> payments) {
        return build(doc -> {
            header(doc, "INVOICE");
            keyValues(doc, new String[][]{
                    {"Invoice No", inv.getInvoiceNo()}, {"Date", inv.getIssuedAt() != null ? inv.getIssuedAt().format(DT) : inv.getCreatedAt().format(DT)},
                    {"Patient", inv.getPatient().getFullName() + " (" + inv.getPatient().getMrn() + ")"}, {"Status", inv.getStatus().name()}});
            PdfPTable t = table(new float[]{4, 1.3f, 1, 1.5f, 1.6f}, "Description", "Type", "Qty", "Unit price", "Amount");
            for (InvoiceItem i : inv.getItems()) {
                row(t, i.getDescription(), i.getSourceType().name(), String.valueOf(i.getQty()), money(i.getUnitPrice()), money(i.getAmount()));
            }
            doc.add(t);
            totals(doc, new String[][]{{"Subtotal", money(inv.getSubtotal())}, {"Discount", money(inv.getDiscount())},
                    {"Total", money(inv.getTotal())}, {"Paid", money(inv.getPaidAmount())}, {"Balance due", money(inv.getBalance())}});
            if (!payments.isEmpty()) {
                doc.add(new Paragraph("Payments", h));
                PdfPTable p = table(new float[]{2, 2.5f, 1.5f, 1.5f}, "Receipt", "Date", "Method", "Amount");
                for (Payment pay : payments) row(p, pay.getReceiptNo(), pay.getReceivedAt().format(DT), pay.getMethod().name(), money(pay.getAmount()));
                doc.add(p);
            }
            footer(doc);
        });
    }

    public byte[] receipt(Payment p) {
        Invoice inv = p.getInvoice();
        return build(doc -> {
            header(doc, "PAYMENT RECEIPT");
            keyValues(doc, new String[][]{
                    {"Receipt No", p.getReceiptNo()}, {"Date", p.getReceivedAt().format(DT)},
                    {"Patient", inv.getPatient().getFullName() + " (" + inv.getPatient().getMrn() + ")"},
                    {"Invoice No", inv.getInvoiceNo()}, {"Payment method", p.getMethod().name() + (p.getReference() != null ? " - " + p.getReference() : "")},
                    {"Received by", p.getReceivedBy()}});
            totals(doc, new String[][]{{"Amount received", money(p.getAmount())}, {"Invoice total", money(inv.getTotal())},
                    {"Total paid", money(inv.getPaidAmount())}, {"Balance due", money(inv.getBalance())}});
            footer(doc);
        });
    }

    /**
     * Laboratory report in the layout used by Sri Lankan hospital laboratories: patient and specimen details,
     * one block per test with result, flag (H / L), units and reference range, then sign-off by the
     * Medical Laboratory Technologist and the Consultant Pathologist.
     */
    public byte[] labReport(LabOrder o) {
        Patient pt = o.getPatient();
        List<LabOrderItem> items = o.getItems().stream().filter(i -> i.getStatus() != Enums.LabItemStatus.CANCELLED).toList();
        var collected = items.stream().map(LabOrderItem::getCollectedAt).filter(java.util.Objects::nonNull).min(java.util.Comparator.naturalOrder());
        var reported = items.stream().map(i -> i.getVerifiedAt() != null ? i.getVerifiedAt() : i.getResultedAt())
                .filter(java.util.Objects::nonNull).max(java.util.Comparator.naturalOrder());
        Font bold = new Font(Font.HELVETICA, 10, Font.BOLD);
        Font sect = new Font(Font.HELVETICA, 9, Font.BOLDITALIC, new Color(60, 60, 60));
        Font note = new Font(Font.HELVETICA, 8.5f, Font.ITALIC, new Color(80, 80, 80));
        Color grey = new Color(235, 238, 240);
        return build(doc -> {
            header(doc, "LABORATORY REPORT");

            // Patient and specimen details, two columns as on a printed report
            PdfPTable info = new PdfPTable(new float[]{1.25f, 2.4f, 1.25f, 1.9f});
            info.setWidthPercentage(100);
            String[][] kv = {
                    {"Patient Name", pt.getFullName(), "Lab No", o.getOrderNo()},
                    {"Age / Sex", pt.getAge() + " Y / " + (pt.getGender() == null ? "-" : cap(pt.getGender().name())), "Patient No", pt.getMrn()},
                    {"Referred by", o.getDoctor() != null ? o.getDoctor().getName() : nz(o.getOrderedBy()), "Requested", o.getCreatedAt().format(DT)},
                    {"Priority", cap(o.getPriority().name()), "Collected", collected.map(DT::format).orElse("-")},
                    {"", "", "Reported", reported.map(DT::format).orElse("Pending")}};
            for (String[] r : kv) {
                for (int c = 0; c < 4; c++) {
                    PdfPCell cell = new PdfPCell(new Phrase(c % 2 == 0 ? (r[c].isEmpty() ? "" : r[c] + " :") : nz(r[c]), c % 2 == 0 ? h : n));
                    cell.setBorder(0);
                    cell.setPaddingBottom(3);
                    info.addCell(cell);
                }
            }
            PdfPTable box = new PdfPTable(1);
            box.setWidthPercentage(100);
            PdfPCell boxCell = new PdfPCell(info);
            boxCell.setPadding(6);
            boxCell.setBorderColor(Color.GRAY);
            box.addCell(boxCell);
            doc.add(box);

            for (LabOrderItem i : items) {
                LabResults.Definition def = labResults.definition(i.getTest());
                Map<String, String> values = labResults.values(i);
                boolean ready = i.getStatus() == Enums.LabItemStatus.VERIFIED || i.getStatus() == Enums.LabItemStatus.RESULTED;

                Paragraph name = new Paragraph(i.getTest().getName().toUpperCase(), new Font(Font.HELVETICA, 11, Font.BOLD, BRAND));
                name.setSpacingBefore(12);
                doc.add(name);
                doc.add(new Paragraph("Specimen: " + i.getTest().getSampleType() + (i.getSampleId() != null ? "    Sample ID: " + i.getSampleId() : "")
                        + (i.getStatus() == Enums.LabItemStatus.RESULTED ? "    (Provisional, not yet verified)" : ""), small));

                PdfPTable t = new PdfPTable(new float[]{3.4f, 1.5f, 0.6f, 1.4f, 2.2f});
                t.setWidthPercentage(100);
                t.setSpacingBefore(4);
                for (String head : new String[]{"Test", "Result", "Flag", "Units", "Reference Range"}) {
                    PdfPCell c = new PdfPCell(new Phrase(head, bold));
                    c.setBackgroundColor(grey);
                    c.setBorder(PdfPCell.BOTTOM | PdfPCell.TOP);
                    c.setPadding(4);
                    t.addCell(c);
                }
                if (!ready) {
                    PdfPCell c = new PdfPCell(new Phrase("Result pending", note));
                    c.setColspan(5);
                    c.setBorder(0);
                    c.setPadding(4);
                    t.addCell(c);
                } else {
                    String section = null;
                    for (LabResults.Param p : def.params()) {
                        if (p.section() != null && !p.section().equals(section)) {
                            section = p.section();
                            PdfPCell c = new PdfPCell(new Phrase(section, sect));
                            c.setColspan(5);
                            c.setBorder(0);
                            c.setPaddingTop(6);
                            t.addCell(c);
                        }
                        String v = values.get(p.name());
                        String flag = labResults.flag(p, pt.getGender(), v);
                        Font vf = flag.isEmpty() ? n : bold;
                        String[] cells = {(p.section() != null ? "   " : "") + p.name(), v == null ? "-" : v, flag, nz(p.unit()),
                                labResults.refText(p, pt.getGender())};
                        for (int k = 0; k < cells.length; k++) {
                            PdfPCell c = new PdfPCell(new Phrase(cells[k], k == 1 || k == 2 ? vf : n));
                            c.setBorder(0);
                            c.setPadding(3);
                            t.addCell(c);
                        }
                    }
                }
                doc.add(t);
                if (ready && i.getRemarks() != null && !i.getRemarks().isBlank())
                    doc.add(new Paragraph("Comment: " + i.getRemarks(), n));
                if (def.note() != null) doc.add(new Paragraph(def.note(), note));
            }

            Paragraph end = new Paragraph("--- End of Report ---", small);
            end.setAlignment(Element.ALIGN_CENTER);
            end.setSpacingBefore(14);
            doc.add(end);

            // Sign-off
            String mlt = names(items.stream().map(LabOrderItem::getResultedBy).toList());
            String checked = names(items.stream().map(LabOrderItem::getVerifiedBy).toList());
            PdfPTable sign = new PdfPTable(2);
            sign.setWidthPercentage(100);
            sign.setSpacingBefore(30);
            String[][] who = {
                    {"Medical Laboratory Technologist", mlt.isEmpty() ? "Name: ............................" : mlt, "SLMC Reg. No: ................"},
                    {"Consultant Pathologist", "Name: ............................", "MBBS, MD (Path)    SLMC Reg. No: ................"}};
            for (String[] w : who) {
                PdfPCell c = new PdfPCell();
                c.setBorder(0);
                c.addElement(new Paragraph("......................................................", n));
                c.addElement(new Paragraph(w[0], bold));
                c.addElement(new Paragraph(w[1], n));
                c.addElement(new Paragraph(w[2], small));
                sign.addCell(c);
            }
            doc.add(sign);
            if (!checked.isEmpty()) doc.add(new Paragraph("Results checked and verified by: " + checked, small));

            doc.add(new Paragraph(" "));
            Paragraph f = new Paragraph("H = above, L = below the reference range. * = not the expected finding. Reference ranges are for adults and may vary "
                    + "with age, sex and method. Results relate only to the specimen tested and should be interpreted with the clinical findings. "
                    + "This is a computer-generated report.", small);
            f.setAlignment(Element.ALIGN_CENTER);
            doc.add(f);
        });
    }

    private String names(List<String> usernames) {
        return usernames.stream().filter(java.util.Objects::nonNull).distinct()
                .map(u -> users.findByUsername(u).map(x -> x.getFullName()).orElse(u))
                .reduce((a, b) -> a + ", " + b).orElse("");
    }

    private static String cap(String s) {
        return s.isEmpty() ? s : s.charAt(0) + s.substring(1).toLowerCase();
    }
    // ───── helpers ─────
    private interface Body { void write(Document d) throws DocumentException; }

    private byte[] build(Body body) {
        try (ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            Document doc = new Document(PageSize.A4, 40, 40, 40, 40);
            PdfWriter.getInstance(doc, out);
            doc.open();
            body.write(doc);
            doc.close();
            return out.toByteArray();
        } catch (Exception e) {
            throw new IllegalStateException("PDF generation failed", e);
        }
    }

    private void header(Document doc, String docTitle) throws DocumentException {
        var hp = props.hospital();
        Paragraph name = new Paragraph(hp.name(), title);
        doc.add(name);
        String phone = hp.phone() == null ? "" : hp.phone().trim();
        doc.add(new Paragraph(phone.isEmpty() ? hp.address() : hp.address() + "  |  " + phone, small));
        doc.add(new Paragraph(" "));
        Paragraph t = new Paragraph(docTitle, new Font(Font.HELVETICA, 13, Font.BOLD));
        t.setAlignment(Element.ALIGN_CENTER);
        doc.add(t);
        doc.add(new Paragraph(" "));
    }

    private void keyValues(Document doc, String[][] kv) throws DocumentException {
        PdfPTable t = new PdfPTable(new float[]{1.3f, 3});
        t.setWidthPercentage(100);
        for (String[] r : kv) {
            PdfPCell k = new PdfPCell(new Phrase(r[0], h));
            PdfPCell v = new PdfPCell(new Phrase(r[1] == null ? "" : r[1], n));
            k.setBorder(0);
            v.setBorder(0);
            k.setPaddingBottom(4);
            t.addCell(k);
            t.addCell(v);
        }
        doc.add(t);
        doc.add(new Paragraph(" "));
    }

    private PdfPTable table(float[] widths, String... heads) {
        PdfPTable t = new PdfPTable(widths);
        t.setWidthPercentage(100);
        for (String s : heads) {
            PdfPCell c = new PdfPCell(new Phrase(s, th));
            c.setBackgroundColor(BRAND);
            c.setPadding(5);
            t.addCell(c);
        }
        return t;
    }

    private void row(PdfPTable t, String... cells) {
        for (String s : cells) {
            PdfPCell c = new PdfPCell(new Phrase(s == null ? "" : s, n));
            c.setPadding(5);
            c.setBorderColor(Color.LIGHT_GRAY);
            t.addCell(c);
        }
    }

    private void totals(Document doc, String[][] rows) throws DocumentException {
        PdfPTable t = new PdfPTable(new float[]{4, 1.6f});
        t.setWidthPercentage(60);
        t.setHorizontalAlignment(Element.ALIGN_RIGHT);
        t.setSpacingBefore(8);
        for (String[] r : rows) {
            PdfPCell k = new PdfPCell(new Phrase(r[0], h));
            PdfPCell v = new PdfPCell(new Phrase(r[1], h));
            k.setBorder(0);
            v.setBorder(0);
            v.setHorizontalAlignment(Element.ALIGN_RIGHT);
            t.addCell(k);
            t.addCell(v);
        }
        doc.add(t);
    }

    private void footer(Document doc) throws DocumentException {
        doc.add(new Paragraph(" "));
        Paragraph f = new Paragraph("This is a computer-generated document. Thank you.", small);
        f.setAlignment(Element.ALIGN_CENTER);
        doc.add(f);
    }

    private String money(BigDecimal v) {
        return props.hospital().currency() + " " + String.format("%,.2f", v == null ? BigDecimal.ZERO : v);
    }

    private static String nz(String s) {
        return s == null ? "" : s;
    }
}
