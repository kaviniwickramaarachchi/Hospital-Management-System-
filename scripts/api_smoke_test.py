#!/usr/bin/env python3
"""
End-to-end API test for the Hospital Management System.
Walks every module from the specification through the real API, as the right role.
Usage: python3 scripts/api_smoke_test.py [base_url]   (default http://localhost:8080)
Needs a freshly seeded demo database (SEED_DEMO_DATA=true).
"""
import json, sys, datetime, urllib.request, urllib.error, uuid

BASE = (sys.argv[1] if len(sys.argv) > 1 else "http://localhost:8080").rstrip("/")
PW = "Hospital@123"
passed, failed = 0, []


def call(method, path, token=None, body=None, raw=False, expect=None, files=None):
    url = BASE + path
    headers = {}
    data = None
    if files:
        boundary = uuid.uuid4().hex
        parts = []
        for name, (fname, content, ctype) in files.items():
            parts.append(f'--{boundary}\r\nContent-Disposition: form-data; name="{name}"; filename="{fname}"\r\nContent-Type: {ctype}\r\n\r\n'.encode() + content + b"\r\n")
        data = b"".join(parts) + f"--{boundary}--\r\n".encode()
        headers["Content-Type"] = f"multipart/form-data; boundary={boundary}"
    elif body is not None:
        data = json.dumps(body).encode()
        headers["Content-Type"] = "application/json"
    if token:
        headers["Authorization"] = "Bearer " + token
    req = urllib.request.Request(url, data=data, method=method, headers=headers)
    try:
        with urllib.request.urlopen(req) as r:
            status, payload = r.status, r.read()
            ctype = r.headers.get("Content-Type", "")
    except urllib.error.HTTPError as e:
        status, payload, ctype = e.code, e.read(), e.headers.get("Content-Type", "")
    if expect is not None and status != expect:
        raise AssertionError(f"{method} {path} -> {status} (expected {expect}): {payload[:300]!r}")
    if raw:
        return status, payload, ctype
    try:
        return status, json.loads(payload) if payload else None
    except ValueError:
        return status, payload


def check(name, fn):
    global passed
    try:
        fn()
        passed += 1
        print(f"  PASS  {name}")
    except Exception as e:  # noqa
        failed.append(name)
        print(f"  FAIL  {name}: {e}")


def login(user):
    _, r = call("POST", "/api/auth/login", body={"username": user, "password": PW}, expect=200)
    return r["accessToken"]


def next_workday_slot(token, doctor_id):
    d = datetime.date.today()
    for i in range(1, 10):
        day = d + datetime.timedelta(days=i)
        _, slots = call("GET", f"/api/doctors/{doctor_id}/slots?date={day}", token, expect=200)
        free = [s for s in slots if s["available"]]
        if free:
            return free
    raise AssertionError("no free slot found")


S = {}
print(f"Testing {BASE}")

# ── Auth & security ──
def t_health():
    _, r = call("GET", "/api/health", expect=200)
    assert r["status"] == "UP"
check("health endpoint", t_health)

def t_logins():
    for u in ["admin", "doctor", "nurse", "reception", "lab", "pharmacist", "accountant"]:
        S[u] = login(u)
check("all 7 roles can log in", t_logins)

def t_unauth():
    call("GET", "/api/patients", expect=401)
check("API rejects requests without a token", t_unauth)

def t_rbac():
    call("GET", "/api/users", S["doctor"], expect=403)
    call("POST", "/api/pharmacy/stock/receive", S["reception"], {"medicineId": 1, "batchNo": "X", "expiryDate": "2030-01-01", "quantity": 1}, expect=403)
    call("GET", "/api/invoices", S["lab"], expect=403)
    call("GET", "/api/reports/revenue", S["doctor"], expect=403)
check("role-based access control blocks other roles", t_rbac)

def t_refresh():
    _, r = call("POST", "/api/auth/login", body={"username": "nurse", "password": PW}, expect=200)
    _, r2 = call("POST", "/api/auth/refresh", body={"refreshToken": r["refreshToken"]}, expect=200)
    assert r2["accessToken"]
    call("POST", "/api/auth/refresh", body={"refreshToken": r["refreshToken"]}, expect=401)  # rotated
check("refresh token works once (rotation)", t_refresh)

def t_password():
    _, u = call("POST", "/api/users", S["admin"], {"username": "tempuser", "fullName": "Temp User", "roleId": 3, "password": "Temp@1234"}, expect=200)
    S["tempuser_id"] = u["id"]
    tok = call("POST", "/api/auth/login", body={"username": "tempuser", "password": "Temp@1234"}, expect=200)[1]
    assert tok["user"]["mustChangePassword"] is True
    call("POST", "/api/auth/change-password", tok["accessToken"], {"currentPassword": "Temp@1234", "newPassword": "short"}, expect=400)
    call("POST", "/api/auth/change-password", tok["accessToken"], {"currentPassword": "Temp@1234", "newPassword": "NewPass@2026"}, expect=204)
    call("POST", "/api/auth/login", body={"username": "tempuser", "password": "NewPass@2026"}, expect=200)
check("user creation, forced and validated password change", t_password)

def t_lockout():
    for _ in range(5):
        call("POST", "/api/auth/login", body={"username": "tempuser", "password": "wrong"}, expect=401)
    _, r = call("POST", "/api/auth/login", body={"username": "tempuser", "password": "NewPass@2026"}, expect=401)
    assert "locked" in r["message"].lower(), r
    call("POST", f"/api/users/{S['tempuser_id']}/unlock", S["admin"], expect=204)
    call("POST", "/api/auth/login", body={"username": "tempuser", "password": "NewPass@2026"}, expect=200)
check("account locks after 5 failed logins; admin unlock", t_lockout)

def t_logout():
    _, r = call("POST", "/api/auth/login", body={"username": "lab", "password": PW}, expect=200)
    call("POST", "/api/auth/logout", r["accessToken"], {"refreshToken": r["refreshToken"]}, expect=204)
    call("POST", "/api/auth/refresh", body={"refreshToken": r["refreshToken"]}, expect=401)
check("logout revokes the session", t_logout)

def t_roles():
    _, roles = call("GET", "/api/roles", S["admin"], expect=200)
    assert len(roles) == 7
    nurse = [r for r in roles if r["name"] == "NURSE"][0]
    perms = set(nurse["permissions"]) | {"report:patient"}
    _, r = call("PUT", f"/api/roles/{nurse['id']}/permissions", S["admin"], {"permissions": sorted(perms)}, expect=200)
    assert "report:patient" in r["permissions"]
check("roles and permission editing", t_roles)

# ── Departments / doctors ──
def t_departments():
    _, d = call("POST", "/api/departments", S["admin"], {"code": "ENT", "name": "ENT Clinic"}, expect=200)
    call("PUT", f"/api/departments/{d['id']}", S["admin"], {"code": "ENT", "name": "Ear, Nose & Throat"}, expect=200)
    S["dept"] = d["id"]
check("department add/update", t_departments)

def t_doctor():
    _, d = call("POST", "/api/doctors", S["admin"], {"firstName": "Asela", "lastName": "Mendis", "departmentId": S["dept"],
        "specialization": "ENT Surgeon", "licenseNo": "SLMC-55555", "consultationFee": 2800, "phone": "0770000000",
        "username": "drasela", "password": "Doctor@2026"}, expect=200)
    S["newdoc"] = d["id"]
    call("PUT", f"/api/doctors/{d['id']}/schedule", S["admin"], [
        {"dayOfWeek": k, "startTime": "08:00", "endTime": "12:00", "slotMinutes": 20} for k in range(1, 8)], expect=200)
    _, sched = call("GET", f"/api/doctors/{d['id']}/schedule", S["reception"], expect=200)
    assert len(sched) == 7
    _, d2 = call("PUT", f"/api/doctors/{d['id']}", S["admin"], {"firstName": "Asela", "lastName": "Mendis", "departmentId": S["dept"],
        "specialization": "Consultant ENT Surgeon", "licenseNo": "SLMC-55555", "consultationFee": 3000}, expect=200)
    assert d2["specialization"] == "Consultant ENT Surgeon"
    call("POST", "/api/auth/login", body={"username": "drasela", "password": "Doctor@2026"}, expect=200)
check("doctor add/update, department assignment, schedule, doctor login", t_doctor)

# ── Patients ──
def t_patient():
    _, p = call("POST", "/api/patients", S["reception"], {"firstName": "Test", "lastName": "Patient", "dob": "1988-05-05",
        "gender": "FEMALE", "phone": "0771234567", "nic": "198812345678", "bloodGroup": "O+"}, expect=200)
    assert p["mrn"].startswith("HMS-")
    S["pid"] = p["id"]
    call("POST", "/api/patients", S["reception"], {"firstName": "Dup", "lastName": "Nic", "dob": "1988-05-05",
        "gender": "FEMALE", "phone": "0771234567", "nic": "198812345678"}, expect=409)
    call("POST", "/api/patients", S["reception"], {"firstName": "", "lastName": "X", "dob": "1988-05-05", "gender": "MALE", "phone": "abc"}, expect=400)
    _, p2 = call("PUT", f"/api/patients/{p['id']}", S["reception"], {"firstName": "Test", "lastName": "Patient", "dob": "1988-05-05",
        "gender": "FEMALE", "phone": "0779999999", "allergies": "Peanuts"}, expect=200)
    assert p2["allergies"] == "Peanuts"
    _, res = call("GET", "/api/patients?q=0779999999", S["nurse"], expect=200)
    assert res["totalElements"] >= 1
    _, res = call("GET", f"/api/patients?q={p['mrn']}", S["doctor"], expect=200)
    assert res["content"][0]["id"] == p["id"]
check("patient register, validation, duplicate NIC, update, search", t_patient)

def t_docs():
    pdf = b"%PDF-1.4\n1 0 obj<<>>endobj\ntrailer<<>>\n%%EOF"
    _, d = call("POST", f"/api/patients/{S['pid']}/documents?category=REFERRAL", S["reception"], files={"file": ("referral.pdf", pdf, "application/pdf")}, expect=200)
    st, body, ctype = call("GET", f"/api/patients/{S['pid']}/documents/{d['id']}", S["doctor"], raw=True, expect=200)
    assert body == pdf
    call("POST", f"/api/patients/{S['pid']}/documents", S["reception"], files={"file": ("x.exe", b"MZ", "application/octet-stream")}, expect=400)
check("upload and download patient documents (type allow-list)", t_docs)

# ── Appointments ──
def t_appointments():
    slots = next_workday_slot(S["reception"], 1)
    _, a = call("POST", "/api/appointments", S["reception"], {"patientId": S["pid"], "doctorId": 1, "startAt": slots[0]["start"], "reason": "Headache"}, expect=200)
    assert a["status"] == "BOOKED" and a["tokenNo"] >= 1
    call("POST", "/api/appointments", S["reception"], {"patientId": S["pid"], "doctorId": 1, "startAt": slots[0]["start"]}, expect=409)
    _, a = call("PATCH", f"/api/appointments/{a['id']}/reschedule", S["reception"], {"startAt": slots[1]["start"]}, expect=200)
    assert a["startAt"].startswith(slots[1]["start"][:16]) and a["rescheduledCount"] == 1
    _, b = call("POST", "/api/appointments", S["reception"], {"patientId": S["pid"], "doctorId": 1, "startAt": slots[2]["start"]}, expect=200)
    _, b = call("PATCH", f"/api/appointments/{b['id']}/cancel", S["reception"], {"reason": "Patient unwell"}, expect=200)
    assert b["status"] == "CANCELLED"
    _, a = call("PATCH", f"/api/appointments/{a['id']}/status", S["nurse"], {"status": "CHECKED_IN"}, expect=200)
    call("PATCH", f"/api/appointments/{a['id']}/status", S["nurse"], {"status": "COMPLETED"}, expect=400)
    S["appt"] = a["id"]
    _, lst = call("GET", f"/api/appointments?from={slots[0]['start'][:10]}&doctorId=1", S["reception"], expect=200)
    assert any(x["id"] == a["id"] for x in lst)
    _, mine = call("GET", f"/api/appointments?from={slots[0]['start'][:10]}&mine=true", S["doctor"], expect=200)
    assert all(x["doctor"]["id"] == 1 for x in mine)
check("book, double-booking blocked, reschedule, cancel, status tracking, doctor's own list", t_appointments)

# ── EMR ──
def t_emr():
    _, e = call("POST", "/api/encounters", S["doctor"], {"appointmentId": S["appt"]}, expect=200)
    S["enc"] = e["id"]
    call("PATCH", f"/api/encounters/{e['id']}/vitals", S["nurse"], {"bloodPressure": "120/80", "pulse": 72, "temperature": 36.8, "weight": 60, "spo2": 99}, expect=200)
    call("PUT", f"/api/encounters/{e['id']}", S["doctor"], {"chiefComplaint": "Headache", "bloodPressure": "120/80", "pulse": 72,
        "notes": "Tension-type headache", "treatmentPlan": "Analgesics, rest"}, expect=200)
    call("POST", f"/api/encounters/{e['id']}/close", S["doctor"], expect=400)  # needs diagnosis
    call("POST", f"/api/encounters/{e['id']}/diagnoses", S["doctor"], {"icd10Code": "G44.2", "description": "Tension-type headache", "primary": True}, expect=200)
    _, rx = call("POST", f"/api/encounters/{e['id']}/prescriptions", S["doctor"], {"items": [
        {"medicineId": 1, "dose": "1 tablet", "frequency": "1-1-1", "durationDays": 3, "quantity": 9},
        {"medicineId": 9, "dose": "1 tablet", "frequency": "1-0-1", "durationDays": 3, "quantity": 6}]}, expect=200)
    S["rx"] = rx["id"]
    call("PUT", f"/api/encounters/{e['id']}", S["doctor2"] if "doctor2" in S else login("doctor2"), {"notes": "x"}, expect=403)
    _, full = call("GET", f"/api/encounters/{e['id']}", S["doctor"], expect=200)
    assert len(full["diagnoses"]) == 1 and len(full["prescriptions"]) == 1
    _, rep = call("POST", "/api/medical-reports", S["doctor"], {"patientId": S["pid"], "encounterId": e["id"], "type": "MEDICAL_CERTIFICATE",
        "title": "Medical certificate", "content": "Unfit for work for 2 days."}, expect=200)
check("visit: vitals (nurse), notes, diagnosis, prescription, other doctor blocked, medical report", t_emr)

# ── Laboratory ──
def t_lab():
    _, o = call("POST", "/api/lab/orders", S["doctor"], {"patientId": S["pid"], "encounterId": S["enc"], "testIds": [1, 2], "priority": "URGENT"}, expect=200)
    S["labo"] = o["id"]
    _, wl = call("GET", "/api/lab/orders?status=REQUESTED", S["lab"], expect=200)
    assert wl[0]["priority"] == "URGENT"
    items = o["items"]
    call("POST", f"/api/lab/items/{items[0]['id']}/result", S["lab"], {"value": "x"}, expect=400)  # sample first
    for it, val, flag in [(items[0], "Normal indices", "NORMAL"), (items[1], "142", "HIGH")]:
        call("PATCH", f"/api/lab/items/{it['id']}/collect", S["lab"], expect=200)
        call("POST", f"/api/lab/items/{it['id']}/result", S["lab"], {"value": val, "flag": flag, "remarks": "Checked"}, expect=200)
        _, o = call("PATCH", f"/api/lab/items/{it['id']}/verify", S["lab"], expect=200)
    assert o["status"] == "COMPLETED", o["status"]
    st, body, ctype = call("GET", f"/api/lab/orders/{o['id']}/report.pdf", S["doctor"], raw=True, expect=200)
    assert body[:4] == b"%PDF" and "pdf" in ctype
    _, t = call("POST", "/api/lab/tests", S["lab"], {"code": "VITD", "name": "Vitamin D", "sampleType": "Blood", "unit": "ng/mL", "referenceRange": "30 - 100", "price": 3500}, expect=200)
check("lab: request, worklist priority, collect, result, verify, PDF report, test catalogue", t_lab)

def t_close():
    _, e = call("POST", f"/api/encounters/{S['enc']}/close", S["doctor"], expect=200)
    assert e["status"] == "CLOSED"
    _, a = call("GET", f"/api/appointments/{S['appt']}", S["reception"], expect=200)
    assert a["status"] == "COMPLETED"
    _, h = call("GET", f"/api/patients/{S['pid']}/history", S["doctor"], expect=200)
    assert len(h["visits"]) == 1 and len(h["visits"][0]["diagnoses"]) == 1 and len(h["reports"]) == 1
check("close visit completes appointment; medical history shows everything", t_close)

# ── Pharmacy ──
def t_pharmacy():
    _, meds = call("GET", "/api/pharmacy/medicines?q=Paracetamol", S["pharmacist"], expect=200)
    before = meds[0]["stockOnHand"]
    _, bl0 = call("GET", "/api/pharmacy/batches?medicineId=1", S["pharmacist"], expect=200)
    fefo_before = bl0[0]["qtyOnHand"]
    _, pend = call("GET", "/api/pharmacy/prescriptions", S["pharmacist"], expect=200)
    assert any(p["id"] == S["rx"] for p in pend)
    rx = [p for p in pend if p["id"] == S["rx"]][0]
    _, rx = call("POST", f"/api/pharmacy/prescriptions/{S['rx']}/dispense", S["pharmacist"], {"lines": [{"itemId": rx["items"][0]["id"], "quantity": 9}]}, expect=200)
    assert rx["status"] == "PARTIAL"
    _, rx = call("POST", f"/api/pharmacy/prescriptions/{S['rx']}/dispense", S["pharmacist"], None, expect=200)
    assert rx["status"] == "DISPENSED"
    _, meds = call("GET", "/api/pharmacy/medicines?q=Paracetamol", S["pharmacist"], expect=200)
    assert meds[0]["stockOnHand"] == before - 9, (before, meds[0]["stockOnHand"])
    # FEFO: the batch expiring in 45 days is used first
    _, bl = call("GET", "/api/pharmacy/batches?medicineId=1", S["pharmacist"], expect=200)
    assert bl[0]["batchNo"] == "PA2312" and bl[0]["qtyOnHand"] == fefo_before - 9, bl[0]
    _, m = call("POST", "/api/pharmacy/medicines", S["pharmacist"], {"code": "VITC", "genericName": "Vitamin C", "form": "Tablet", "strength": "500 mg", "unitPrice": 4, "reorderLevel": 50}, expect=200)
    _, b = call("POST", "/api/pharmacy/stock/receive", S["pharmacist"], {"medicineId": m["id"], "batchNo": "VC01", "expiryDate": "2028-12-31", "quantity": 500, "costPrice": 2, "supplier": "ABC Pharma"}, expect=200)
    _, b = call("POST", "/api/pharmacy/stock/adjust", S["pharmacist"], {"batchId": b["id"], "quantityChange": -5, "reason": "Damaged"}, expect=200)
    assert b["qtyOnHand"] == 495
    _, al = call("GET", "/api/pharmacy/alerts", S["pharmacist"], expect=200)
    assert len(al["expired"]) >= 1 and len(al["expiringSoon"]) >= 1 and len(al["lowStock"]) >= 1
    _, w = call("POST", "/api/pharmacy/stock/write-off-expired", S["pharmacist"], expect=200)
    assert w["batches"] >= 1
check("pharmacy: queue, partial + full dispense, FEFO, stock, receive, adjust, expiry & low-stock alerts, write-off", t_pharmacy)

# ── Admissions ──
def t_admission():
    _, beds = call("GET", "/api/beds", S["nurse"], expect=200)
    free = [b for b in beds if b["status"] == "AVAILABLE"]
    _, a = call("POST", "/api/admissions", S["reception"], {"patientId": S["pid"], "doctorId": 1, "bedId": free[0]["id"], "reason": "Observation"}, expect=200)
    call("POST", "/api/admissions", S["reception"], {"patientId": S["pid"], "doctorId": 1, "bedId": free[1]["id"], "reason": "x"}, expect=409)
    _, a = call("PATCH", f"/api/admissions/{a['id']}/transfer", S["nurse"], {"bedId": free[1]["id"]}, expect=200)
    assert a["bed"]["id"] == free[1]["id"]
    _, a = call("PATCH", f"/api/admissions/{a['id']}/discharge", S["doctor"], {"summary": "Recovered well. Review in 1 week."}, expect=200)
    assert a["status"] == "DISCHARGED"
    _, inv = call("GET", f"/api/invoices?patientId={S['pid']}", S["accountant"], expect=200)
    adm_inv = [i for i in inv["content"] if i.get("admissionId") == a["id"]][0]
    assert sum(1 for it in adm_inv["items"] if it["sourceType"] == "ADMISSION") == 2
    S["adm_inv"] = adm_inv["id"]
check("admit, duplicate admission blocked, transfer, discharge, bed charges billed", t_admission)

# ── Billing ──
def t_billing():
    _, inv = call("GET", f"/api/invoices?patientId={S['pid']}&status=OPEN", S["accountant"], expect=200)
    opd = [i for i in inv["content"] if i.get("admissionId") is None][0]
    kinds = {it["sourceType"] for it in opd["items"]}
    assert {"CONSULTATION", "LAB", "PHARMACY"} <= kinds, kinds
    _, opd = call("POST", f"/api/invoices/{opd['id']}/items", S["reception"], {"description": "Dressing", "qty": 1, "unitPrice": 500}, expect=200)
    _, opd = call("POST", f"/api/invoices/{opd['id']}/issue", S["accountant"], {"discount": 100}, expect=200)
    assert opd["status"] == "ISSUED" and float(opd["total"]) == float(opd["subtotal"]) - 100
    call("POST", f"/api/invoices/{opd['id']}/payments", S["reception"], {"amount": float(opd["total"]) + 1, "method": "CASH"}, expect=400)
    _, p1 = call("POST", f"/api/invoices/{opd['id']}/payments", S["reception"], {"amount": 1000, "method": "CASH"}, expect=200)
    _, d = call("GET", f"/api/invoices/{opd['id']}", S["accountant"], expect=200)
    assert d["invoice"]["status"] == "PARTIALLY_PAID"
    _, p2 = call("POST", f"/api/invoices/{opd['id']}/payments", S["reception"], {"amount": float(d["invoice"]["balance"]), "method": "CARD", "reference": "VISA-4242"}, expect=200)
    _, d = call("GET", f"/api/invoices/{opd['id']}", S["accountant"], expect=200)
    assert d["invoice"]["status"] == "PAID"
    for path in [f"/api/invoices/{opd['id']}/pdf", f"/api/payments/{p2['id']}/receipt"]:
        st, body, ctype = call("GET", path, S["accountant"], raw=True, expect=200)
        assert body[:4] == b"%PDF"
    _, pay = call("POST", f"/api/invoices/{S['adm_inv']}/payments", S["accountant"], {"amount": 1, "method": "CASH"}, expect=200)
check("billing: auto charges, manual charge, discount, overpay blocked, partial + full payment, invoice & receipt PDF", t_billing)

# ── Staff ──
def t_staff():
    _, e = call("POST", "/api/employees", S["admin"], {"firstName": "New", "lastName": "Staff", "designation": "Attendant", "departmentId": 1, "salary": 55000}, expect=200)
    call("PUT", f"/api/employees/{e['id']}", S["admin"], {"firstName": "New", "lastName": "Staff", "designation": "Senior Attendant", "departmentId": 2}, expect=200)
    today = datetime.date.today().isoformat()
    _, sheet = call("GET", f"/api/attendance?date={today}", S["accountant"], expect=200)
    entries = [{"employeeId": r["employee"]["id"], "status": "PRESENT", "checkIn": "08:00"} for r in sheet[:5]]
    _, r = call("POST", "/api/attendance", S["accountant"], {"date": today, "entries": entries}, expect=200)
    _, sheet = call("GET", f"/api/attendance?date={today}", S["accountant"], expect=200)
    assert sum(1 for r in sheet if r.get("status") == "PRESENT") >= 5
    d1 = (datetime.date.today() + datetime.timedelta(days=20)).isoformat()
    _, l = call("POST", "/api/leave-requests", S["nurse"], {"type": "ANNUAL", "fromDate": d1, "toDate": d1, "reason": "Trip"}, expect=200)
    call("POST", "/api/leave-requests", S["nurse"], {"type": "ANNUAL", "fromDate": d1, "toDate": d1}, expect=409)
    _, mine = call("GET", "/api/leave-requests", S["nurse"], expect=200)
    assert all(x["employee"]["firstName"] == "Ishara" for x in mine)
    _, l = call("PATCH", f"/api/leave-requests/{l['id']}/decision", S["admin"], {"status": "APPROVED"}, expect=200)
    assert l["status"] == "APPROVED"
check("staff: register, department change, attendance sheet, leave apply/overlap/approve", t_staff)

# ── Reports & dashboard ──
def t_reports():
    _, d = call("GET", "/api/dashboard", S["admin"], expect=200)
    for k in ["totalPatients", "todaysAppointments", "revenueToday", "pendingLabRequests", "pharmacyAlerts", "revenueTrend"]:
        assert k in d, k
    _, d = call("GET", "/api/dashboard", S["nurse"], expect=200)
    assert "revenueToday" not in d
    frm = (datetime.date.today() - datetime.timedelta(days=30)).isoformat()
    for t in ["patients", "appointments", "revenue", "pharmacy", "laboratory", "staff"]:
        _, r = call("GET", f"/api/reports/{t}?from={frm}", S["admin"], expect=200)
        assert r["rows"], t
        st, body, ctype = call("GET", f"/api/reports/{t}?from={frm}&format=csv", S["admin"], raw=True, expect=200)
        assert "csv" in ctype and body.count(b"\n") >= 2
    call("GET", "/api/reports/staff", S["pharmacist"], expect=403)
    call("GET", "/api/reports/pharmacy", S["pharmacist"], expect=200)
check("dashboard per role; all 6 reports in JSON and CSV; report permissions", t_reports)

# ── Admin extras / audit ──
def t_wards():
    _, w = call("POST", "/api/wards", S["admin"], {"name": "Cardiac Ward", "type": "GENERAL", "dailyRate": 6000, "bedCount": 3}, expect=200)
    _, ws = call("GET", "/api/wards", S["nurse"], expect=200)
    assert [x for x in ws if x["name"] == "Cardiac Ward"][0]["totalBeds"] == 3
check("ward and bed setup", t_wards)

def t_audit():
    _, a = call("GET", "/api/audit-logs?size=200", S["admin"], expect=200)
    actions = {x["action"] for x in a["content"]}
    assert {"LOGIN", "LOGIN_FAILED", "ACCOUNT_LOCKED", "CREATE", "UPDATE", "VIEW"} <= actions, actions
    call("GET", "/api/audit-logs", S["doctor"], expect=403)
check("audit log records logins, lockouts, changes and record views", t_audit)

print(f"\n{passed} passed, {len(failed)} failed")
if failed:
    print("Failed: " + ", ".join(failed))
    sys.exit(1)
