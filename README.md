# BudgetlyV1.0

# Budgetly — App Documentation
## 1) Overview

Budgetly is a personal finance tracker built with Flutter and Firebase.
It supports multiple “books” (accounts) and different book types:

Personal Ledger: Income & expenses by month

Debt Book: Track money you gave/received (who owes who)

Fee Book: Track paid vs unpaid fees by month

Recurring Book: Track repeating monthly payments and total income

The app stores everything per-user in Firestore under:
users/{uid}/books/{bookId}/...

## 2) Tech Stack
Frontend

Flutter

Provider (state management)

Backend

Firebase Auth (login / user identity)

Cloud Firestore (data storage)

(Optional later) Firebase Storage (receipts/images)

## 3) Project Structure (Recommended)

Example structure based on what you’re using:

lib/
  core/
    constants/
      app_colors.dart
    widgets/
      gradient_header.dart
      app_drawer.dart
  features/
    books/
      models/
        book_model.dart
      providers/
        books_provider.dart
      view/
        personal_ledger_view.dart
        debt_book_view.dart
        fee_book_view.dart
        recurring_book_view.dart
      book_detail_screen.dart

    ledgers/
      models/
        ledger_entry_model.dart
      providers/
        ledger_provider.dart
      widgets/
        add_ledger_entry_sheet.dart

    recurring/
      providers/
        recurring_provider.dart   (if you have)
      models/
        payment_model.dart        (if you have)

## 4) Core Concepts
4.1 Books

A Book is like an account/project/category (personal, debt, fee, recurring).
It has a name, currency, type, and balance.

Types

personal

debt

fee

recurring

4.2 Ledger Entries

Ledger entries are transactions stored in:

users/{uid}/books/{bookId}/entries/{entryId}

Entry types:

"in" => increase (income / received / paid)

"out" => decrease (expense / given / unpaid)

4.3 Month Filtering

Each entry stores monthKey like "YYYY-MM" derived from entryDate.
This is the key for filtering history by month.

## 5) Firestore Data Model (Schema)
5.1 Users

Path
users/{uid}

You can store profile fields here (optional):

{
  "name": "Mohamed",
  "email": "mohamed@example.com",
  "createdAt": "timestamp"
}

5.2 Books

Path
users/{uid}/books/{bookId}

Example:

{
  "name": "My Personal Book",
  "type": "personal",
  "currency": "USD",
  "balance": 120.50,
  "isRecurring": false,
  "totalIncome": 0,          // optional for recurring optimization
  "createdAt": "timestamp",
  "updatedAt": "timestamp"
}

5.3 Ledger Entries

Path
users/{uid}/books/{bookId}/entries/{entryId}

Example:

{
  "title": "Lunch",
  "note": "With friends",
  "category": "Food",
  "entryType": "out",
  "amount": 5.00,
  "entryDate": "timestamp",
  "monthKey": "2026-01",
  "createdAt": "timestamp",
  "updatedAt": "timestamp"
}

5.4 Recurring Members (if used)

Path
users/{uid}/books/{bookId}/members/{memberId}

Example:

{
  "name": "Student A",
  "phone": "25261...",
  "createdAt": "timestamp",
  "updatedAt": "timestamp"
}

5.5 Recurring Payments (if used)

Path
users/{uid}/books/{bookId}/payments/{paymentId}

Example:

{
  "memberId": "abc",
  "memberName": "Student A",
  "monthKey": "2026-01",
  "dueAmount": 10,
  "amount": 10,
  "status": "PAID",
  "paidAt": "timestamp|null",
  "createdAt": "timestamp",
  "updatedAt": "timestamp"
}

## 6) Firestore Rules (Complete)

Your current rules are missing /entries (ledger entries).
Here is a complete ruleset for everything you’ve shown:

rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    function signedIn() { return request.auth != null; }
    function isOwner(uid) { return signedIn() && request.auth.uid == uid; }

    match /users/{uid} {
      allow read, write: if isOwner(uid);

      match /books/{bookId} {
        allow read, write: if isOwner(uid);

        // ✅ ledger entries
        match /entries/{entryId} {
          allow read, write: if isOwner(uid);
        }

        // ✅ recurring: members
        match /members/{memberId} {
          allow read, write: if isOwner(uid);
        }

        // ✅ recurring: payments
        match /payments/{paymentId} {
          allow read, write: if isOwner(uid);
        }
      }
    }
  }
}


This covers books, entries, members, payments for all book types.

## 7) How Balance Updates Work (Important)
7.1 Personal / Debt / Fee books (LedgerProvider)

When you add an entry:

in adds to book.balance

out subtracts from book.balance

Inside a Firestore transaction:

Create entry doc

Update book.balance

7.2 Recurring books (Total Income Optimization)

Instead of summing payments every time, you can store:
books/{bookId}.totalIncome

Then UI listens to the book document for fast updates.

## 8) UI Screens
8.1 BookDetailScreen

Shows one header (GradientHeader)

Loads correct view based on book.type:

personal → PersonalLedgerView

debt → DebtBookView

fee → FeeBookView

recurring → RecurringBookView

8.2 PersonalLedgerView

Month selector (year + 12 chips)

Top summary:

monthly net balance

income count/total

expense count/total

Entries list filtered by monthKey

8.3 DebtBookView

Uses “RECEIVED / GIVEN”

Monthly net change = received - given

Status message uses sign of balance:

positive => they owe you

negative => you owe them

8.4 FeeBookView

Uses “PAID / UNPAID”

Monthly net change = paid - unpaid

## 9) Setup Guide
9.1 Requirements

Flutter installed

Firebase project created

Android Studio / VS Code configured

9.2 Firebase Setup

Create Firebase project

Enable Authentication (Email/Password)

Create Firestore database

Add Android app package

Download google-services.json into:
android/app/google-services.json

9.3 Install & Run
flutter pub get
flutter run

## 10) Common Problems & Fixes
Problem A: Entries show for a millisecond then disappear

Causes

Firestore permission denied (rules missing /entries)

Query requires index / orderBy field missing

Some entries have null entryDate or monthKey

Fix

Add /entries rules (see rules section)

Ensure entryDate always stored

Ensure monthKey always stored

Problem B: Add button not working

Common causes

Sheet crashes because it expects parameters you didn’t pass (existing, inLabel, outLabel)

Provider not registered above the widget tree

Fix

Wrap app with providers in main:

MultiProvider(
  providers: [
    ChangeNotifierProvider(create: (_) => LedgerProvider()),
    ChangeNotifierProvider(create: (_) => BooksProvider()),
  ],
  child: MyApp(),
);

Problem C: Other months not showing

Cause

Your selector shows only 12 months of selected year (good)

But your entries’ monthKey might be wrong (like "2026-1" not "2026-01")

Fix
Always generate monthKey with padLeft:

final mm = d.month.toString().padLeft(2, '0');
final monthKey = "${d.year}-$mm";

## 11) Recommended Improvements (Next)

✅ Add updateEntry() in LedgerProvider (edit mode)

✅ Add monthly balance caching per month (optional)

✅ Add export to PDF/CSV

✅ Add category charts

✅ Add backup/restore

## 12) Versioning & Releases

Recommended version format:

1.0.0 initial

1.1.0 edit entries + better month history

1.2.0 analytics + export

## 13) Credits

Built with Flutter & Firebase

UI includes GradientHeader and modern card layout
