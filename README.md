
# CampusLab

## Campus Lab Equipment and Maker-Space Loan System

CSCI410 - Project 2

## Project Overview

CampusLab is a Flutter mobile application designed to manage university laboratory equipment, reservations, equipment loans and returns.

The system connects students, lab attendants and administrators through a centralized online database.

## User Roles

### 1. Student / Borrower

- Search equipment by category and laboratory.
- View equipment details and available quantities.
- Select pickup and return dates.
- Create equipment reservations.
- View upcoming and active loans.
- View completed and returned loans.
- Receive pickup and return reminders.
- Manage personal profile.

### 2. Lab Attendant

- Register new laboratory equipment.
- Manage equipment stock.
- Manage laboratory availability and pickup windows.
- View scheduled reservations.
- Manage active equipment loans.
- Process equipment returns.
- Receive pickup and return notifications.

### 3. Administrator

- View the lab attendant directory.
- Monitor equipment inventory.
- View laboratory availability.
- View and filter equipment reservations.
- Monitor loan statistics.
- View top borrowers using charts.
- View popular equipment using charts.

## Authentication and Security

- User registration and login.
- CAPTCHA verification.
- Email verification before account creation.
- Role-based access.
- Persistent login for 24 hours.
- Manual logout.
- Session token validation.

## Reservation Management

The system includes validation mechanisms to:

- Prevent overlapping student reservations.
- Prevent reservations exceeding available stock.
- Enforce laboratory capacity limits.
- Prevent overlapping pickup windows.
- Protect existing reservations when updating stock or capacity.

## Email Notifications

Automated email reminders notify students and lab attendants one hour before scheduled equipment pickup and return times.

Email delivery is handled through Brevo, with scheduled reminder processing through cron-job.org.

## Technologies Used

- Flutter
- Dart
- PHP REST API
- MySQL
- Wasmer Cloud Hosting
- Brevo Email Service
- cron-job.org
- Git and GitHub

## System Architecture

Flutter Mobile Application
        |
        | HTTPS / JSON
        |
Hosted PHP REST API
        |
        |
MySQL Database

## Database

The relational MySQL database contains 13 tables:

| Table | Purpose |
|---|---|
| users | User accounts and roles |
| sessions | Authentication sessions |
| email_verifications | Email verification |
| branches | Laboratories and capacity |
| menu | Equipment information |
| branch_stock | Equipment stock by laboratory |
| pickup_slots | Availability windows |
| orders | Equipment reservations |
| order_items | Reserved equipment details |
| reminders | Pickup and return reminders |
| cart | Legacy application structure |
| favorites | Legacy application structure |
| products | Legacy application structure |

The database creation file is:

CampusLab_Database.sql

This file contains the database schema without private
user records, passwords or session tokens.

## Hosted API

https://ashrafslayman-dev5-php-starter.wasmer.app

The application communicates with the hosted PHP API
and online MySQL database.

## Installation and Execution

Requirements:

- Flutter SDK
- Dart SDK
- Android Studio or Visual Studio Code
- Internet connection

Clone the repository:

```bash
git clone -b campuslab https://github.com/ashrafslayman-dev5/coffeelab-flutter.git
```

Open the project directory:

```bash
cd coffeelab-flutter
```

Install dependencies:

```bash
flutter pub get
```

Run the application:

```bash
flutter run
```

Build the Android APK:

```bash
flutter build apk --release
```

APK output location:

```text
build/app/outputs/flutter-apk/app-release.apk
```

## Testing

The application was tested on:

- Google Chrome
- Samsung Galaxy A17 physical Android phone

Testing covered:

- Student, lab attendant and administrator dashboards.
- Equipment search and reservations.
- Stock and laboratory capacity validation.
- Equipment collection and return.
- Email reminders.
- Persistent login and session expiration.
- Administrative statistics and charts.
- Responsive dashboard layouts.

## Project Information

Course: CSCI410

Project: Project 2

Project Type: Individual Project

Application: CampusLab

Academic Year: 2026-2027
