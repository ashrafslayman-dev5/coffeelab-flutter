
# CoffeeLab Equipment Loan System

## CSCI410 - Project 2

**Student:** Ashraf Slayman

## Project Overview

CoffeeLab is a mobile equipment loan management application developed using Flutter, PHP, and MySQL.

The system allows customers to search for available equipment, submit reservations, manage their loans, and receive automatic reminders. Staff members manage equipment, stock quantities, availability windows, and equipment returns. Administrators monitor system activity and usage statistics.

## Technologies Used

| Component | Technology |
|---|---|
| Frontend | Flutter and Dart |
| Backend | PHP REST API |
| Database | MySQL |
| Cloud Hosting | Wasmer |
| CAPTCHA | Cloudflare Turnstile |
| Email Service | Brevo |
| Automatic Scheduling | Cron-job.org |
| Version Control | GitHub |

## User Roles

### Customer (Borrower)

- Search equipment by name and category.
- Filter equipment by branch and pickup time.
- Select return dates and required quantities.
- View available equipment units.
- Submit equipment reservations.
- View upcoming, active, and completed loans.
- Cancel eligible reservations.
- Receive pickup and return reminders.
- View account information.

### Staff (Attendant)

- Register new equipment.
- Manage equipment stock.
- Create and update pickup windows.
- Manage reservation capacity.
- View scheduled and active loans.
- Update reservation status.
- Process equipment returns.
- View reminder notifications.

### Administrator

- View staff directory.
- View equipment inventory.
- Monitor availability windows.
- View and filter loan records.
- View loan statistics.
- View top borrower charts.
- View popular equipment charts.

## Scheduling and Conflict Management

The backend implements validation rules to:

- Prevent overlapping customer reservations.
- Prevent reservations exceeding available stock.
- Enforce pickup window capacity limits.
- Prevent conflicting availability window changes.
- Prevent stock reductions that conflict with existing loans.
- Validate pickup and return times.

## Authentication and Security

- Role-based authentication.
- CAPTCHA protection for login and registration.
- Email verification before account creation.
- Password hashing.
- Secure session token storage.
- Persistent login for 24 hours.
- Server-side session validation.
- Session invalidation during logout.
- Environment variables for private backend credentials.

## Automatic Reminders

The reminder system uses Cron-job.org to execute the hosted PHP reminder processing endpoint every minute.

Reminders are designed to notify customers and staff:

- One hour before scheduled equipment pickup.
- One hour before the equipment return deadline.

The reminder system uses Brevo for email delivery.

## System Architecture

Flutter Mobile Application
        |
        | HTTPS / JSON
        v
Online PHP REST API (Wasmer)
        |
        v
Online MySQL Database

Cron-job.org
        |
        v
PHP Reminder Processing
        |
        v
Brevo Email Service

## Database Structure

The relational MySQL database contains 13 tables:

- branch_stock
- branches
- cart
- email_verifications
- favorites
- menu
- order_items
- orders
- pickup_slots
- products
- reminders
- sessions
- users

The database schema is available in:

[CoffeeLab_Database.sql](CoffeeLab_Database.sql)

The SQL file contains the table definitions without private user records.

## Repository Structure

    coffeelab-flutter/
    ├── android/
    ├── assets/
    ├── backend/
    ├── lib/
    │   ├── screens/
    │   │   ├── auth/
    │   │   ├── customer/
    │   │   ├── staff/
    │   │   └── admin/
    │   ├── services/
    │   ├── theme/
    │   └── main.dart
    ├── test/
    ├── web/
    ├── CoffeeLab_Database.sql
    ├── pubspec.yaml
    └── README.md

## Hosted Backend API

https://ashrafslayman-dev5-php-starter.wasmer.app/

The PHP API and MySQL database are hosted online.

## Installation Instructions

Clone the repository:

    git clone https://github.com/ashrafslayman-dev5/coffeelab-flutter.git

Open the project:

    cd coffeelab-flutter

Install Flutter dependencies:

    flutter pub get

Run the application in Chrome:

    flutter run -d chrome --web-port=8080

Build the Android APK:

    flutter build apk --release

The generated APK is located at:

    build/app/outputs/flutter-apk/app-release.apk

## Backend Configuration

The backend requires an online MySQL database and the
appropriate environment variables for database access,
CAPTCHA verification, email delivery, and reminder processing.

Private credentials are not intended to be stored in the
public repository.

For a separate deployment, import the provided SQL schema
into a compatible hosted MySQL database and configure the
required accounts, branches, equipment, and availability
windows.

## Testing Status

- Flutter static analysis: zero errors and zero warnings.
- Basic automated application test: passed.
- Android release APK build: successful.
- Customer, staff, and administrator panels: implemented.
- Equipment reservation: tested.
- Stock and scheduling conflict protection: tested.
- Persistent session restoration and expiration: tested.
- Automatic pickup email delivery: tested.

Physical Android device testing and final return reminder
verification remain pending.

## Project Information

Course: CSCI410

Project: Project 2

Application: CoffeeLab Equipment Loan System

Developed by: Ashraf Slayman
