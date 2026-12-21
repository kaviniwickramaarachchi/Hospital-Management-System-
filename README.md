# Hospital Management System, version 1

A complete hospital management system built from `Hospital_system.pdf`.

| Part | Technology |
|---|---|
| Backend API | Spring Boot 4.2 on Java 21 (Spring Security with JWT, Spring Data JPA, Flyway) |
| Database | MySQL 8 |
| Frontend | Flutter 3.50 (web in Chrome, Android, Windows) |
| Printing | PDF invoices, receipts and lab reports; CSV export for every report |

There are two parts that run at the same time:

1. **The backend** (Spring Boot) on **http://localhost:8080**. It talks to MySQL.
2. **The Flutter app**, which you run from Android Studio (in Chrome or on an Android emulator). It talks to the backend.

The backend also contains a ready-built copy of the web app, so once it is running you can simply open http://localhost:8080 in any browser.

---

## 1. Run it on your computer with Android Studio (step by step, Windows)

### Step 1: Install what you need (once)

| What | Where | Notes |
|---|---|---|
| **Android Studio** | https://developer.android.com/studio | You probably have it already |
| **Flutter SDK 3.50 or newer** | https://docs.flutter.dev/get-started/install/windows | If you already have Flutter, run `flutter upgrade` in a terminal |
| **Flutter plugin** for Android Studio | Android Studio > Settings > Plugins > search "Flutter" > Install | Also installs the Dart plugin. Restart Android Studio |
| **MySQL Server 8** | https://dev.mysql.com/downloads/installer/ | Choose "Server only" or "Developer default". Remember the **root password** you set |
| **Java 21** | Usually nothing to do | The start script uses the Java that comes with Android Studio. If it says Java 21 was not found, install https://adoptium.net/temurin/releases/?version=21 |
| **Google Chrome** | https://www.google.com/chrome/ | To run the web app from Android Studio |

### Step 2: Prepare MySQL (once)

1. Open **MySQL Workbench** (installed with MySQL) and connect to your local server as `root`.
2. Click **File > Open SQL Script...** and choose `database/setup_mysql.sql` from this project.
3. Click the **lightning bolt** button to run it. The last line should say *MySQL is ready for the Hospital Management System*.

This creates the `hms` database and a `hms` user with the password `hms_password`. The backend creates all the tables and the demo data by itself the first time it starts.

> **Prefer to use your root account instead?** Skip the script and open `backend/src/main/resources/application.properties`. Change these two lines:
> ```properties
> spring.datasource.username=root
> spring.datasource.password=YOUR_ROOT_PASSWORD
> ```

The database settings in `application.properties` are:

```properties
server.port=8080
spring.datasource.url=jdbc:mysql://localhost:3306/hms?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=Asia/Colombo&createDatabaseIfNotExist=true
spring.datasource.username=hms
spring.datasource.password=hms_password
```

### Step 3: Open the project in Android Studio

1. **File > Open...** and select the **`frontend`** folder inside this project (not the top folder).
2. If Android Studio asks, set the Flutter SDK path (Settings > Languages & Frameworks > Flutter).
3. When the yellow bar says "Pub get has not been run", click **Get dependencies**. Or open the **Terminal** tab at the bottom and run `flutter pub get`.

### Step 4: Start the backend

Choose **one** of these:

* **From Android Studio:** in the run configuration list at the top, choose **"1. Backend (Spring Boot + MySQL)"** and press the green **Run** button.
* **From the Terminal tab** in Android Studio:
  ```
  ..\scripts\start-backend.bat
  ```
* **From File Explorer:** double-click `scripts\start-backend.bat`.

Wait until you see **`Started HmsApplication`**. The first start takes about 20 seconds because it creates the tables and demo data. **Leave this running.**

Check it works: open http://localhost:8080/api/health in a browser. It should show `{"status":"UP",...}`.

### Step 5: Run the Flutter app

1. In the **device list** at the top of Android Studio, choose **Chrome (web)**.
2. Choose the run configuration **"2. Flutter app (Chrome or emulator)"** (or `main.dart`) and press **Run**.
3. Chrome opens the app. Sign in with one of the demo accounts below.

**Android emulator:** start an emulator from Device Manager, pick it in the device list, and press Run. The app automatically uses `http://10.0.2.2:8080`, which is how the emulator reaches the backend on your computer.

**Real Android phone:** the phone and computer must be on the same Wi-Fi. Find your computer's IP address (run `ipconfig` and look for "IPv4 Address", for example 192.168.1.20). Then add this to **Additional run args** in the run configuration:
```
--dart-define=API_URL=http://192.168.1.20:8080
```
Windows Firewall may ask to allow Java on private networks. Click **Allow**.

### Step 6: Sign in

All demo accounts use the password **`Hospital@123`**.

| Username | Role | Try this |
|---|---|---|
| `admin` | Administrator | Users, roles & permissions, departments, wards & beds, audit log, doctors |
| `reception` | Receptionist | Register a patient, book/reschedule/cancel appointments, check in, admit, bills and payments |
| `nurse` | Nurse | Check-in, vitals, inpatients and bed board |
| `doctor` | Doctor (Dr. Nuwan Fernando) | Consultations: start a visit, vitals, notes, diagnosis, prescription, lab tests, certificate, close visit |
| `doctor2` | Doctor (Dr. Shalini Wijesinghe) | Same, for a second doctor |
| `lab` | Lab technician | Collect samples, enter and verify results, print the lab report |
| `pharmacist` | Pharmacist | Dispense prescriptions, receive stock, expiry and low-stock alerts, write off expired stock |
| `accountant` | Accountant | Invoices, discounts, payments, receipts, revenue reports, staff attendance and leave |

A full patient journey to try: **reception** books an appointment and checks the patient in, then **doctor** opens Consultations and starts the visit, adds a diagnosis, prescribes, and orders lab tests. **Lab** collects the samples, enters results and verifies them. **Pharmacist** dispenses the medicines. Finally, **accountant** or **reception** opens the bill, finalises it, takes payment and prints the receipt.

---

## 2. Common problems

| Problem | Fix |
|---|---|
| Login says *Cannot reach the server* | The backend is not running. Do Step 4 and wait for `Started HmsApplication` |
| Backend window shows `Access denied for user 'hms'@'localhost'` | Run `database/setup_mysql.sql` (Step 2), or put your root user and password in `application.properties` |
| Backend shows `Communications link failure` | MySQL is not running. Open Windows **Services** and start **MySQL80** |
| `Port 8080 was already in use` | Another program uses port 8080. Close it, or set `server.port=8081` in `application.properties` and run the app with `--dart-define=API_URL=http://localhost:8081` |
| `Java 21 or newer was not found` | Install Java 21 from https://adoptium.net (choose the .msi and tick "Set JAVA_HOME") |
| Flutter says the SDK version is too old | Run `flutter upgrade` (version 3.50 or newer is needed) |
| Backend log says *Could not create audit trigger* | Run `database/setup_mysql.sql` as root once and restart the backend. The app works without the triggers, but they lock the audit log inside MySQL |
| Want to start again with fresh demo data | Stop the backend, run `database/reset_database.sql` in Workbench, and start the backend again |
| Android emulator shows *Cannot reach the server* | Make sure the backend is running on the computer. The emulator uses `10.0.2.2:8080` automatically |

---

## 3. Changing the code

* **Flutter app:** edit files in `frontend/lib`. Use hot reload in Android Studio (the lightning icon) to see changes at once.
* **Backend:** edit files in `backend/src/main/java`, then run `scripts\rebuild-backend.bat`. The Maven wrapper is included, so you don't need to install Maven. It needs internet the first time. Then start the backend again.
* **Settings** such as the hospital name, currency or database are in `backend/src/main/resources/application.properties`. Restart the backend after changing them; no rebuild is needed.
* **One-file build** (web app inside the backend, for a server): `scripts\build.bat`. Then copy `backend\target\hms-backend-1.0.0.jar` to the server and run it with Java 21.

API documentation (Swagger) is at http://localhost:8080/api/docs while the backend runs.

---

## 4. What is included (mapped to the PDF)

| PDF module | Where in the app |
|---|---|
| User management: register, login, roles, permissions | Admin: Users, Roles & permissions (editable matrix), Departments, Wards & beds, Audit log |
| Patient management: registration, profile, history, documents | Patients list and search, patient record with history, appointments, lab, admissions, documents (PDF/JPEG/PNG upload) and billing |
| Doctor management: profile, department, schedule | Doctors: profile cards, weekly schedule editor, optional doctor login |
| Appointments: book, cancel, reschedule, status | Appointments: day list and week calendar, free-slot picker, double-booking protection, check-in, status tracking, tokens |
| Electronic medical records | Consultations queue and visit screen: vitals, notes, ICD-10 diagnoses, prescriptions, lab requests, medical certificates/referrals |
| Laboratory: requests, samples, results, reports | Lab worklist, sample collection, results with reference ranges and flags, verification, PDF report, test catalogue |
| Pharmacy: inventory, prescriptions, stock, expiry | Prescription queue with first-expiry-first-out dispensing, medicines, batches, receive/adjust stock, expiry and low-stock alerts, write-off, stock movements |
| Billing: consultation, lab, pharmacy, admission charges | Charges are added automatically as services happen. Generate bill, add charge, discount, finalise, receive payment (cash, card, bank, insurance), print invoice and receipt |
| Inpatient / outpatient | Admit, transfer bed, discharge (bed-days billed), bed board, OPD visits |
| Staff: register, attendance, department, leave | Staff directory, daily attendance sheet, leave requests and approval |
| Reports | Patient, appointment, revenue, pharmacy, laboratory and staff reports with charts, date range and CSV export |
| Dashboard | Total patients, today's appointments, revenue, lab requests, pharmacy alerts, inpatients, queue |

Security (PDF non-functional requirements):

* Passwords hashed with BCrypt. New and reset passwords must be changed at first sign-in. Rule: at least 8 characters with letters and digits.
* Role-based access control on every API endpoint; menus show only what each role may use.
* Account locks for 15 minutes after 5 wrong passwords; an admin can unlock it.
* Automatic sign-out after 15 minutes without activity.
* Audit log of sign-ins, lockouts, every change, and every view of a medical record. MySQL triggers stop anyone editing or deleting audit rows.
* Daily backups: `scripts\backup.bat` (Windows Task Scheduler), `scripts/backup.sh` (cron), or the Docker `backup` service.

---

## 5. Running on a server (optional)

### Docker

```bash
cp .env.example .env        # change the passwords and JWT_SECRET
docker compose up -d --build
```

Open http://<server>:8080. Compose runs MySQL 8.4, the app, and a daily backup into `./backups`.

### Without Docker

Install Java 21 and MySQL 8, run `database/setup_mysql.sql`, then `scripts/start-backend.sh` (Linux/macOS) or `scripts\start-backend.bat` (Windows). For real patients, set `hms.seed-demo-data=false` on an empty database (only an `admin` account with password `Hospital@123` is created and must be changed), and change `hms.jwt.secret`.

### Backups

* Windows: schedule `scripts\backup.bat` daily in Task Scheduler (keeps 14 copies).
* Linux: `30 1 * * * /path/to/hms/scripts/backup.sh` in cron (keeps 14 daily and 8 weekly copies, plus uploaded documents).
* Restore: `mysql -u hms -p hms < hms_<date>.sql` (unzip `.gz` files first).

---

## 6. Testing

* `scripts/api_smoke_test.py` runs 24 end-to-end API scenarios against a running backend with fresh demo data: `python scripts/api_smoke_test.py http://localhost:8080`.
* The Flutter UI was also tested end to end in Chrome (Flutter debug server plus the backend on 8080), covering every role and module.

---

## 7. Project layout

```
backend/                  Spring Boot application (open in IntelliJ if you want to edit Java)
  mvnw, mvnw.cmd          Maven wrapper (no Maven install needed)
  src/main/java/com/hms/  config, domain (entities), repo, service, web (REST controllers), seed (demo data)
  src/main/resources/     application.properties, db/migration (Flyway SQL)
frontend/                 Flutter app (open this folder in Android Studio)
  .run/                   Android Studio run configurations
  lib/core/               API client, session, theme
  lib/screens/            one file per screen
  lib/widgets/            shared UI components
database/                 setup_mysql.sql, reset_database.sql
scripts/                  start-backend, rebuild-backend, build, backup (.bat and .sh), api_smoke_test.py
docker-compose.yml, Dockerfile, .env.example
```

---

## 8. Known limits

* The Android build is set up (internet permission, plain-HTTP access to the backend, emulator address, saving and opening PDFs on the device), but run it once on your emulator to confirm.
* The Windows `.bat` scripts mirror the `.sh` scripts; run them once on your machine to confirm.
* `docker-compose.yml` and the `Dockerfile` are provided for container deployment.
* SMS/email notifications and online payment gateways are not in the PDF scope and are not included.
