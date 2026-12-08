# CampusConnect University Group — Salesforce Platform Solution Documentation

## 1. Business Context & Problem Statement
CampusConnect University Group operates engineering and management colleges across three Indian campuses in **Tamil Nadu**, **Kerala**, and **Gujarat**, admitting students from **India** and three neighbouring countries: **Nepal**, **Sri Lanka**, and **Bangladesh**. All monetary fields operate in **Indian Rupees (₹)** as the org's single corporate currency.

### Legacy Operational Pain Points Solved
* **Fragmented Admissions:** Spreadsheet and email tracking caused applicants to drop between stages. CampusConnect enforces a single `Application__c` record per applicant moving through a structured stage pipeline (`Draft` → `Submitted` → `Documents Verified` → `Interview Scheduled` → `Shortlisted` → `Offered` → `Admitted` / `Rejected`).
* **Seat Over-Allocation:** Manual tracking promised seats beyond approved capacity. Automated roll-ups, validation rules, and Apex seat-matrix enforcement block admissions once filled seats reach approved intake.
* **Inconsistent Scholarships & Offer Letters:** Campus-specific ad-hoc scholarship decisions are replaced by a two-tier Approval Process (`≤ 50%` approved by Admissions Head; `> 50%` escalated to Dean of Academics) and automated Visualforce PDF offer letter generation (`OfferLetterExtension`).
* **Uncontrolled Placement Drives:** Paper drive signups allowed ineligible students to apply and obscured offer acceptance rates. The Lightning Web Component **Placement Drive Board** (`driveBoard`, `studentCard`, `driveFilters`) enforces `EligibilityEngine` rules (`CGPA__c` and `Active_Backlogs__c`) before shortlisting and tracks offers through acceptance.
* **Executive Blind Spots:** A dynamic **CampusConnect Command Centre** dashboard and 7 summary/matrix/joined reports give leadership real-time visibility filtered by Campus and Programme.

---

## 2. Data Model Architecture

### Core Standard & Custom Objects
| Object API Name | Type | Key Relationships & Fields | Purpose |
| :--- | :--- | :--- | :--- |
| `Account` | Standard | Partner Company accounts (`Industry`, `BillingCity`) | Stores recruiting organizations hosting placement drives. |
| `Contact` | Standard | Student & Faculty records (`CGPA__c`, `Active_Backlogs__c`, `Nationality__c`, `Programme__c`) | Represents applicants, enrolled students, and faculty interviewers. |
| `Campus__c` | Custom | `Campus_Code__c`, `State__c` (`Tamil Nadu`, `Kerala`, `Gujarat`) | Models physical university campuses. |
| `Programme__c` | Custom | Lookup/Master-Detail to `Campus__c`; `Programme_Code__c`, `Total_Intake__c`, `Filled_Seats__c` (Roll-Up Summary) | Tracks academic programs and real-time seat capacity. |
| `Application__c` | Custom | Master-Detail to `Programme__c`, Lookup to `Contact`; Record Types: `Domestic`, `International`; Auto-Number `APP-{000000}` | Central admissions pipeline record per applicant. |
| `Interview__c` | Custom | Master-Detail/Lookup to `Application__c`, Lookup to `Contact` (Interviewer); `Score__c`, `Remarks__c` | Captures faculty interview evaluations. |
| `Scholarship__c` | Custom | Lookup to `Application__c`; `Percentage__c`, `Amount__c` (₹), `Approval_Status__c` | Tracks merit/need scholarships and multi-tier approvals. |
| `Placement_Drive__c` | Custom | Lookup to `Campus__c`, Lookup to `Account` (Company); `Job_Role__c`, `CTC__c` (₹), `Minimum_CGPA__c`, `Maximum_Active_Backlogs__c` | Defines company recruitment drives and eligibility thresholds. |
| `Drive_Application__c` | Custom | Master-Detail/Lookup to `Placement_Drive__c` and `Contact`; `Status__c` (`Shortlisted`, `Offered`, `Accepted`, `Declined`) | Tracks student progression and offer outcomes per drive. |
| `Eligibility_Rule__mdt` | Custom Metadata | `Programme_Code__c`, `Min_CGPA__c`, `Max_Backlogs__c`, `Required_Entrance_Score__c` | Declarative, admin-configurable eligibility thresholds evaluated by Apex without code changes. |

---

## 3. Security & Persona Access Model

Developer Edition license limits (2 Salesforce + 3 Salesforce Platform licenses) are mapped across 7 business personas using 4 active user logins:

| Persona | Developer Edition User | License & Profile | Role, Public Group & Sharing Mechanism |
| :--- | :--- | :--- | :--- |
| **Admissions Officer** | You (System Admin) | Salesforce (`System Administrator`) | Full CRUD/View All; runs merit lists and document verification. |
| **Dean of Academics** | You (System Admin) | Salesforce (`System Administrator`) | Tier-2 Scholarship Approver (`> 50%`); views full 3-campus Dynamic Dashboard. |
| **Admissions Head** | Test User A | Salesforce (`CampusConnect Base` + Admissions Head PS) | Owns campus seat matrix; Tier-1 Scholarship Approver (`≤ 50%`). |
| **Campus Director** | Test User A (Role Switched) | Salesforce (`CampusConnect Base`) | Role Hierarchy restricts record visibility and Dynamic Dashboard data to assigned campus. |
| **International Office** | Test User A (Public Group) | Salesforce (`CampusConnect Base`) | Criteria-based Sharing Rule grants Read-Only access to `Application__c` where `Nationality__c != 'India'`. |
| **Faculty Interviewer** | Test User B | Salesforce Platform (`CampusConnect Base` + Faculty PS) | OWD = `Private` on `Interview__c`; Apex Managed Sharing (`InterviewSharingHandler`) grants `Read/Edit` only to the assigned interviewer. |
| **Placement Officer** | Test User C | Salesforce Platform (`CampusConnect Base` + Placement PS) | Runs `Placement_Drive__c`, uses Placement Drive Board LWC, and updates `Drive_Application__c` offers. |

---

## 4. Automation Strategy: Flow vs. Apex Architecture

### Declarative vs. Programmatic Design Decisions
| Requirement | Chosen Tool | Architectural Rationale |
| :--- | :--- | :--- |
| **Walk-In Applicant Intake** | Screen Flow (`Walk_in_Application`) | Multi-screen guided UI with duplicate email lookup, conditional Contact creation, file upload, and fault screens. |
| **Stage Transitions & Notifications** | Record-Triggered Flow | Low-code field updates, task creation, and email alerts on `Application__c` status changes. |
| **Stale Offer Expiry** | Scheduled Flow | Daily batch check expiring `Offered` applications past their 7-day acceptance deadline to release reserved seats. |
| **Scholarship Tier Routing** | Approval Process | Standard multi-step approval routing (`≤ 50%` Admissions Head; `> 50%` Dean of Academics) with record locking. |
| **Cross-Object Eligibility Rules** | Apex (`EligibilityEngine`) | Evaluates Custom Metadata (`Eligibility_Rule__mdt`) across Applications and Placement Drives with bulkified caching (`Map<String, Eligibility_Rule__mdt>`). |
| **Bulk Merit Ranking & Seat Cap** | Apex Trigger + Batch/Queueable (`ApplicationTrigger`, `MeritListJob`) | Enforces atomic seat-intake caps under concurrent DML and sorts/ranks applicants deterministically. |
| **Dynamic Interview Sharing** | Apex Trigger Handler (`InterviewSharingHandler`) | Programmatically inserts/deletes `Interview__Share` records whenever `Interviewer__c` changes—impossible via declarative rules for dynamic user lookups. |

---

## 5. Apex, LWC & Visualforce Architecture

### Apex Layer (`WITH USER_MODE` & Bulkified)
* **`EligibilityEngine`:** Queries `Eligibility_Rule__mdt` by `Programme_Code__c` and validates student CGPA, active backlogs, and entrance scores.
* **`ApplicationTrigger` & `ApplicationTriggerHandler`:** Enforces seat availability checks before `Admitted` stage updates and invokes `MeritListJob`.
* **`InterviewSharingHandler`:** Manages `Interview__Share` rows (`RowCause = Manual`) for assigned Faculty Interviewers.
* **`OfferLetterExtension`:** StandardController extension on `Application__c` powering the Visualforce `renderAs="pdf"` admission offer letter template with ₹ fee/scholarship breakdowns.
* **`DriveBoardController`:** `@AuraEnabled(cacheable=true)` methods querying eligible `Contact` records via `EligibilityEngine` (`WITH USER_MODE`) and `@AuraEnabled` DML method to bulk-create `Drive_Application__c` shortlists.

### Lightning Web Components & LMS
* **`DriveFilterChannel__c` (Lightning Message Service):** Decouples sibling components on the `Placement_Drive__c` record page, broadcasting `{ programme, minCgpa, maxBacklogs }` filter payloads.
* **`driveFilters` (Publisher LWC):** Sidebar filter controls publishing filter changes over `DriveFilterChannel__c`.
* **`driveBoard` (Subscriber & Container LWC):** Subscribes to `DriveFilterChannel__c`, calls `DriveBoardController`, renders filtered student cards, and handles bulk shortlisting with toast notifications.
* **`studentCard` (Child Presentation LWC):** Displays student summary and dynamic CSS CGPA badges (`badge-green` for `≥ 8.5`, `badge-amber` for `7.0–8.49`, `badge-grey` for `< 7.0`).

---

## 6. Reports, Executive Dashboard & Testing

### Analytics Suite (`CampusConnect Analytics` Folder)
* **Custom Report Types (`Other Reports`):** `Applications with Programme & Campus`, `Programmes with Seat Utilization`, `Placement Drives with Drive Applications`, `Students with or without Drive Applications`.
* **7 Source Reports:** `Applications This Cycle`, `Campus Seat Utilization` (summary formula `Filled_Seats__c:SUM / Total_Intake__c:SUM`), `Admission Pipeline Funnel`, `Applications by Country`, `Placement Rate & CTC by Programme`, `Weekly Accepted Offers Trend`, and `Pending Documents & Unplaced Students` (Joined Report with weekly Monday 8:00 AM subscription).
* **Dynamic Dashboard (`CampusConnect Command Centre`):** Configured as **View Dashboard As: The dashboard viewer** with **Campus** and **Programme** filters, top-down layout (KPI Metric + 95% Target Gauge + Country Donut → Funnel + Weekly Line → Programme Bar Charts), and Red/Amber/Green thresholds.

### Testing & Quality Assurance
* **Apex Unit Tests:** `EligibilityEngineTest`, `ApplicationTriggerTest`, `MeritListJobTest`, `OfferLetterExtensionTest`, `InterviewSharingHandlerTest`, and `DriveBoardControllerTest` achieving **> 81% org-wide code coverage** (`@isTest` positive, negative, bulk 200-record, and `System.runAs` persona tests).
* **LWC Jest Unit Test:** `studentCard.test.js` verifying badge CSS classes and event dispatching (excluded from metadata push via `**/__tests__/**` in `.forceignore`).

---

## 7. Known Limitations & Future Enhancements
1. **Developer Edition Dynamic Dashboard Cap:** Developer Edition orgs limit dynamic dashboards (usually up to 3 org-wide); additional executive views must use static running users unless upgraded to Enterprise/Unlimited Edition.
2. **Developer Edition User License Pool:** Only 2 Salesforce and 3 Salesforce Platform licenses are available, requiring role/group switching on `Test User A` to demonstrate Admissions Head, Campus Director, and International Office personas.
3. **Single Corporate Currency (₹):** International student fees and scholarships are stored in INR (₹); multi-currency display (`USD`/`NPR`/`LKR`/`BDT`) would require enabling Advanced Currency Management.
4. **Synchronous Shortlist Batch Size:** `DriveBoardController` processes UI shortlists synchronously per drive; drives exceeding 1,000+ eligible students should offload shortlist insertion to a Queueable job.
