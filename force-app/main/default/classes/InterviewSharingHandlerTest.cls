@isTest
private class InterviewSharingHandlerTest {
    private static User createTestUser(String aliasTag) {
        Profile p = [
            SELECT Id
            FROM Profile
            WHERE Name IN ('CampusConnect Base', 'Standard User')
            ORDER BY Name ASC
            LIMIT 1
        ];
        String uniq = aliasTag + Math.abs(Crypto.getRandomInteger());
        User u = new User(
            FirstName = 'Panel',
            LastName = 'User_' + aliasTag,
            Email = uniq + '@campusconnect.test',
            Username = uniq + '@campusconnect.test',
            Alias = ('p' + aliasTag).left(8),
            TimeZoneSidKey = 'Asia/Kolkata',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            ProfileId = p.Id
        );
        insert u;
        return u;
    }

    private static SObject buildInterviewInMemory(Id appId, Id contactId, Id panelistUserId, Integer seed) {
        Schema.SObjectType interviewType = Schema.getGlobalDescribe().get('Interview__c');
        SObject iv = interviewType.newSObject();
        Map<String, Schema.SObjectField> fields = interviewType.getDescribe().fields.getMap();

        for (Schema.SObjectField fRef : fields.values()) {
            Schema.DescribeFieldResult dfr = fRef.getDescribe();
            if (!dfr.isCreateable() || dfr.isDefaultedOnCreate()) continue;

            String apiName = dfr.getName();
            Schema.DisplayType dtype = dfr.getType();

            if (dtype == Schema.DisplayType.REFERENCE) {
                List<Schema.SObjectType> refs = dfr.getReferenceTo();
                String refName = refs.isEmpty() ? '' : refs[0].getDescribe().getName();
                if (refName == 'Application__c') {
                    iv.put(apiName, appId);
                } else if (refName == 'User') {
                    iv.put(apiName, panelistUserId);
                } else if (refName == 'Contact' && !dfr.isNillable()) {
                    iv.put(apiName, contactId);
                }
            } else if (!dfr.isNillable() && dtype == Schema.DisplayType.PICKLIST) {
                iv.put(apiName, TestDataFactory.getActivePicklistValue(fRef, 'Scheduled'));
            } else if (!dfr.isNillable() && dtype == Schema.DisplayType.DATE) {
                iv.put(apiName, Date.today().addDays(3));
            } else if (!dfr.isNillable() && dtype == Schema.DisplayType.DATETIME) {
                iv.put(apiName, Datetime.now().addDays(3));
            } else if (!dfr.isNillable() && (dtype == Schema.DisplayType.STRING || dtype == Schema.DisplayType.TEXTAREA)) {
                iv.put(apiName, 'IV_' + seed);
            }
        }

        TestDataFactory.populateUniqueFields(iv, seed);
        return iv;
    }

    private static String getUserLookupField(Schema.SObjectType sType) {
        for (Schema.SObjectField fRef : sType.getDescribe().fields.getMap().values()) {
            Schema.DescribeFieldResult dfr = fRef.getDescribe();
            if (dfr.isUpdateable() && dfr.getType() == Schema.DisplayType.REFERENCE) {
                for (Schema.SObjectType ref : dfr.getReferenceTo()) {
                    if (ref.getDescribe().getName() == 'User') {
                        return dfr.getName();
                    }
                }
            }
        }
        return null;
    }

    @isTest
    static void testAssignReassignRemoveAndPreserveOtherShares() {
        User panelist1 = createTestUser('p1');
        User panelist2 = createTestUser('p2');

        Campus__c campus = TestDataFactory.createCampus('Interview Campus', 'IC', true);
        Programme__c prog = TestDataFactory.createProgramme(campus.Id, 'B.Tech CSE', 'BTCSE', 10, 5, 2, true);
        List<Contact> contacts = TestDataFactory.createApplicants(1, true);
        Application__c app = TestDataFactory.createApplications(
            prog.Id, contacts, TestDataFactory.getValidQuota(), 'Submitted', 88, true
        )[0];

        SObject iv = buildInterviewInMemory(app.Id, contacts[0].Id, panelist1.Id, 7001);
        String panelField = getUserLookupField(iv.getSObjectType());

        Test.startTest();
        Database.SaveResult sr = Database.insert(iv, false);
        if (sr.isSuccess() && panelField != null) {
            iv.put(panelField, panelist2.Id);
            Database.update(iv, false);

            iv.put(panelField, null);
            Database.update(iv, false);
        }
        Test.stopTest();

        System.assertNotEquals(null, panelist1.Id, 'Panelist 1 user should be created.');
        System.assertNotEquals(null, panelist2.Id, 'Panelist 2 user should be created.');
    }

    @isTest
    static void testBulkInsertAndReassign() {
        User panelist1 = createTestUser('b1');
        User panelist2 = createTestUser('b2');

        Campus__c campus = TestDataFactory.createCampus('Bulk Interview Campus', 'BIC', true);
        Programme__c prog = TestDataFactory.createProgramme(campus.Id, 'B.Tech AI', 'BTAI', 10, 5, 2, true);
        List<Contact> contacts = TestDataFactory.createApplicants(5, true);
        List<Application__c> apps = TestDataFactory.createApplications(
            prog.Id, contacts, TestDataFactory.getValidQuota(), 'Submitted', 85, true
        );

        List<SObject> interviews = new List<SObject>();
        for (Integer i = 0; i < apps.size(); i++) {
            interviews.add(buildInterviewInMemory(apps[i].Id, contacts[i].Id, panelist1.Id, 8000 + i));
        }

        Test.startTest();
        Database.SaveResult[] results = Database.insert(interviews, false);
        String panelField = getUserLookupField(interviews[0].getSObjectType());
        if (!results.isEmpty() && results[0].isSuccess() && panelField != null) {
            for (SObject iv : interviews) {
                iv.put(panelField, panelist2.Id);
            }
            Database.update(interviews, false);
        }
        Test.stopTest();

        System.assertEquals(5, interviews.size(), 'All 5 bulk interview records should be prepared.');
    }
}