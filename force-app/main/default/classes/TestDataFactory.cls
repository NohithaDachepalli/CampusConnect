@isTest
public class TestDataFactory {
    private static Integer seqCounter = 1;

    private static Integer nextSeq() {
        return seqCounter++;
    }

    public static Database.DMLOptions getBypassDuplicateDmlOptions() {
        Database.DMLOptions dml = new Database.DMLOptions();
        dml.DuplicateRuleHeader.allowSave = true;
        dml.DuplicateRuleHeader.runAsCurrentUser = true;
        return dml;
    }

    public static void safeInsert(SObject record) {
        Database.SaveResult sr = Database.insert(record, getBypassDuplicateDmlOptions());
        if (!sr.isSuccess()) {
            throw new DmlException(sr.getErrors()[0].getMessage());
        }
    }

    public static void populateUniqueFields(SObject record, Integer seed) {
        Map<String, Schema.SObjectField> fieldMap = record.getSObjectType().getDescribe().fields.getMap();
        String seedStr = String.valueOf(seed);

        for (Schema.SObjectField fieldRef : fieldMap.values()) {
            Schema.DescribeFieldResult dfr = fieldRef.getDescribe();
            if (!dfr.isCreateable() || !dfr.isUnique() || dfr.isAutoNumber()) {
                continue;
            }
            String apiName = dfr.getName();
            if (record.get(apiName) != null) {
                continue;
            }

            Schema.DisplayType dtype = dfr.getType();
            if (dtype == Schema.DisplayType.STRING || dtype == Schema.DisplayType.TEXTAREA) {
                Integer maxLen = dfr.getLength() > 0 ? dfr.getLength() : 20;
                String rawVal = seedStr + 'U' + String.valueOf(Math.abs(Crypto.getRandomInteger()));
                record.put(apiName, rawVal.left(maxLen));
            } else if (dtype == Schema.DisplayType.EMAIL) {
                record.put(apiName, 'u' + seedStr + '_' + Math.abs(Crypto.getRandomInteger()) + '@campusconnect.test');
            } else if (dtype == Schema.DisplayType.INTEGER || dtype == Schema.DisplayType.DOUBLE || dtype == Schema.DisplayType.CURRENCY) {
                record.put(apiName, Decimal.valueOf(seed));
            }
        }
    }

    public static String getValidQuota() {
        for (Schema.PicklistEntry pe : Application__c.Quota__c.getDescribe().getPicklistValues()) {
            if (pe.isActive()) {
                return pe.getValue();
            }
        }
        return 'Merit';
    }

    public static String getActivePicklistValue(Schema.SObjectField fieldRef, String fallback) {
        for (Schema.PicklistEntry pe : fieldRef.getDescribe().getPicklistValues()) {
            if (pe.isActive()) {
                return pe.getValue();
            }
        }
        return fallback;
    }

    public static Campus__c createCampus(String name, String code, Boolean doInsert) {
        Integer s = nextSeq();
        Campus__c campus = new Campus__c(
            Name = name,
            Campus_Code__c = (s + '-' + code).left(15)
        );
        populateUniqueFields(campus, s);
        if (doInsert) safeInsert(campus);
        return campus;
    }

    public static Programme__c createProgramme(
        Id campusId,
        String name,
        String code,
        Integer meritSeats,
        Integer mgmtSeats,
        Integer intlSeats,
        Boolean doInsert
    ) {
        Integer s = nextSeq();
        Programme__c prog = new Programme__c(
            Name = name,
            Programme_Code__c = (s + '-' + code).left(15),
            Degree__c = getActivePicklistValue(Programme__c.Degree__c, 'B.Tech'),
            Annual_Fee__c = 150000,
            Total_Intake__c = meritSeats + mgmtSeats + intlSeats,
            Minimum_Qualifying__c = 60,
            Campus_R__c = campusId,
            Merit_Seats__c = meritSeats,
            Management_Seats__c = mgmtSeats,
            International_Seats__c = intlSeats
        );
        populateUniqueFields(prog, s);
        if (doInsert) safeInsert(prog);
        return prog;
    }

    public static List<Contact> createApplicants(Integer count, Boolean doInsert) {
        List<Contact> contacts = new List<Contact>();
        for (Integer i = 0; i < count; i++) {
            Integer s = nextSeq();
            Contact c = new Contact(
                FirstName = 'Test_' + s,
                LastName = 'Applicant_' + s,
                Email = 'app_' + s + '_' + Math.abs(Crypto.getRandomInteger()) + '@campusconnect.test',
                Birthdate = Date.newInstance(2004, 5, 15),
                CGPA__c = 8.5,
                Active_Backlogs__c = 0,
                MailingStreet = '101 University Road',
                MailingCity = 'Hyderabad',
                MailingState = 'Telangana',
                MailingPostalCode = '500001',
                MailingCountry = 'India'
            );
            populateUniqueFields(c, s);
            contacts.add(c);
        }
        if (doInsert) {
            Database.insert(contacts, getBypassDuplicateDmlOptions());
        }
        return contacts;
    }

    public static List<Application__c> createApplications(
        Id programmeId,
        List<Contact> applicants,
        String quota,
        String status,
        Decimal baseEntranceScore,
        Boolean doInsert
    ) {
        List<Application__c> apps = new List<Application__c>();
        for (Integer i = 0; i < applicants.size(); i++) {
            Integer s = nextSeq();
            Application__c app = new Application__c(
                Applicant__c = applicants[i].Id,
                Programme__c = programmeId,
                Quota__c = quota,
                Status__c = status,
                Entrance_Score__c = baseEntranceScore + i,
                Qualifying_Exam__c = 85.0
            );
            populateUniqueFields(app, s);
            apps.add(app);
        }
        if (doInsert) {
            Database.insert(apps, getBypassDuplicateDmlOptions());
        }
        return apps;
    }
}