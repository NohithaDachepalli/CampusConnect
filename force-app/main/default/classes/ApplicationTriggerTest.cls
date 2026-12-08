@isTest
private class ApplicationTriggerTest {
    @isTest
    static void testSeatIntakeGuardOnBulkInsert() {
        Campus__c campus = TestDataFactory.createCampus('South Campus', 'SC', true);
        Programme__c prog = TestDataFactory.createProgramme(campus.Id, 'B.Tech ECE', 'BTECE', 2, 2, 2, true);
        String quota = TestDataFactory.getValidQuota();

        List<Contact> contacts = TestDataFactory.createApplicants(204, true);
        List<Application__c> submittedBatch = new List<Application__c>();
        for (Integer i = 0; i < 200; i++) {
            Application__c app = new Application__c(
                Applicant__c = contacts[i].Id,
                Programme__c = prog.Id,
                Quota__c = quota,
                Status__c = 'Submitted',
                Entrance_Score__c = 70
            );
            TestDataFactory.populateUniqueFields(app, 1000 + i);
            submittedBatch.add(app);
        }
        Database.insert(submittedBatch, TestDataFactory.getBypassDuplicateDmlOptions());

        // Try offering 4 seats when only 2 seats exist
        List<Application__c> offerBatch = new List<Application__c>();
        for (Integer i = 200; i < 204; i++) {
            Application__c app = new Application__c(
                Applicant__c = contacts[i].Id,
                Programme__c = prog.Id,
                Quota__c = quota,
                Status__c = 'Offered',
                Entrance_Score__c = 90
            );
            TestDataFactory.populateUniqueFields(app, 2000 + i);
            offerBatch.add(app);
        }

        Test.startTest();
        Database.SaveResult[] insertResults = Database.insert(offerBatch, false);
        Test.stopTest();

        Integer successCount = 0;
        Integer blockedCount = 0;
        for (Database.SaveResult sr : insertResults) {
            if (sr.isSuccess()) successCount++;
            else blockedCount++;
        }

        System.assertEquals(2, successCount, 'Exactly 2 Offered inserts should succeed within seat cap.');
        System.assertEquals(2, blockedCount, 'Remaining 2 Offered inserts should be blocked by trigger.');
    }

    @isTest
    static void testSeatIntakeGuardOnUpdate() {
        Campus__c campus = TestDataFactory.createCampus('Central Update Campus', 'CUC', true);
        Programme__c prog = TestDataFactory.createProgramme(campus.Id, 'B.Tech IT', 'BTIT', 2, 2, 2, true);
        String quota = TestDataFactory.getValidQuota();
        List<Contact> contacts = TestDataFactory.createApplicants(3, true);

        // Fill both available seats first
        TestDataFactory.createApplications(
            prog.Id, new List<Contact>{ contacts[0], contacts[1] }, quota, 'Offered', 90, true
        );
        // Create a 3rd application in Submitted status
        Application__c thirdApp = TestDataFactory.createApplications(
            prog.Id, new List<Contact>{ contacts[2] }, quota, 'Submitted', 85, true
        )[0];

        Test.startTest();
        thirdApp.Status__c = 'Offered';
        Database.SaveResult updateRes = Database.update(thirdApp, false);
        Test.stopTest();

        System.assertEquals(false, updateRes.isSuccess(), 'Updating a 3rd application to Offered should be blocked when seats are full.');
    }

    @isTest
    static void testTriggerBypassViaCustomSetting() {
        Campus__c campus = TestDataFactory.createCampus('West Campus', 'WC', true);
        Programme__c prog = TestDataFactory.createProgramme(campus.Id, 'B.Tech Mech', 'BTME', 1, 1, 1, true);
        String quota = TestDataFactory.getValidQuota();
        List<Contact> contacts = TestDataFactory.createApplicants(2, true);

        Trigger_Settings__c setting = Trigger_Settings__c.getOrgDefaults();
        setting.Disable_Application_Trigger__c = true;
        upsert setting;

        Test.startTest();
        List<Application__c> apps = TestDataFactory.createApplications(prog.Id, contacts, quota, 'Offered', 80, true);
        Test.stopTest();

        System.assertEquals(2, [SELECT COUNT() FROM Application__c WHERE Programme__c = :prog.Id AND Status__c = 'Offered'],
            'Both records should insert when trigger bypass is active.');
    }
}