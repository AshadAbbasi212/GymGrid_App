from io import BytesIO

from reportlab.lib import colors
from reportlab.lib.pagesizes import letter
from reportlab.lib.units import inch
from reportlab.pdfgen import canvas

from app.models.payment import Payment
from app.services.serializers import format_money


def generate_payment_receipt_pdf(payment: Payment) -> bytes:
    buffer = BytesIO()
    pdf = canvas.Canvas(buffer, pagesize=letter)
    width, height = letter

    # Header bar
    pdf.setFillColor(colors.HexColor("#101113"))
    pdf.rect(0, height - 1.2 * inch, width, 1.2 * inch, fill=True, stroke=False)

    pdf.setFillColor(colors.white)
    pdf.setFont("Helvetica-Bold", 20)
    pdf.drawString(0.75 * inch, height - 0.65 * inch, "GymGrid Payment Receipt")
    pdf.setFont("Helvetica", 10)
    pdf.drawString(0.75 * inch, height - 0.92 * inch, f"Receipt #: GG-PAY-{payment.id:06d}")

    y = height - 1.75 * inch
    pdf.setFillColor(colors.HexColor("#0f172a"))

    gym_name = payment.gym.name if payment.gym else f"Gym #{payment.gym_id}"
    gym_address = payment.gym.address if payment.gym else ""
    gym_phone = payment.gym.contact_number if payment.gym else ""

    pdf.setFont("Helvetica-Bold", 12)
    pdf.drawString(0.75 * inch, y, gym_name)
    pdf.setFont("Helvetica", 10)
    pdf.setFillColor(colors.HexColor("#475569"))
    if gym_address:
        y -= 0.22 * inch
        pdf.drawString(0.75 * inch, y, gym_address)
    if gym_phone:
        y -= 0.2 * inch
        pdf.drawString(0.75 * inch, y, f"Contact: {gym_phone}")

    y -= 0.45 * inch
    pdf.setStrokeColor(colors.HexColor("#cbd5e1"))
    pdf.line(0.75 * inch, y, width - 0.75 * inch, y)

    member = payment.member
    member_name = (
        member.user.full_name if member and member.user else f"Member #{payment.member_id}"
    )
    member_email = member.user.email if member and member.user else ""
    plan_name = (
        member.membership_plan.name
        if member and member.membership_plan
        else "Membership Fee"
    )

    currency = payment.gym.currency if payment.gym else "USD"
    rows = [
        ("Member Name", member_name),
        ("Member Email", member_email or "N/A"),
        ("Membership Plan", plan_name),
        ("Payment Date", payment.payment_date.isoformat()),
        ("Due Date", payment.due_date.isoformat() if payment.due_date else "N/A"),
        ("Payment Method", payment.payment_method.value.upper()),
        ("Payment Status", payment.status.value.upper()),
        ("Amount", format_money(payment.amount, currency)),
    ]
    if payment.notes:
        rows.append(("Notes", payment.notes))

    y -= 0.4 * inch
    for label, value in rows:
        pdf.setFillColor(colors.HexColor("#64748b"))
        pdf.setFont("Helvetica-Bold", 10)
        pdf.drawString(0.75 * inch, y, f"{label}:")
        pdf.setFillColor(colors.HexColor("#0f172a"))
        pdf.setFont("Helvetica", 10)
        pdf.drawString(2.6 * inch, y, value)
        y -= 0.32 * inch

    y -= 0.25 * inch
    pdf.setStrokeColor(colors.HexColor("#cbd5e1"))
    pdf.line(0.75 * inch, y, width - 0.75 * inch, y)
    y -= 0.35 * inch
    pdf.setFillColor(colors.HexColor("#64748b"))
    pdf.setFont("Helvetica-Oblique", 9)
    pdf.drawString(
        0.75 * inch,
        y,
        "Thank you for training with GymGrid. Keep this receipt for your records.",
    )

    pdf.showPage()
    pdf.save()
    return buffer.getvalue()
