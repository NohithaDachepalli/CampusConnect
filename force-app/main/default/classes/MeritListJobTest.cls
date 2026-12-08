@isTest
private class MeritListJobTest {
    @isTest
    static void testMeritRankingAndOfferRelease() {
        Campus__c campus = TestDataFactory.createCampus('East Campus', 'EC', true);
        // Set 2 seats per quota bucket so whichever active Quota__c picklist value is first has 2 seats
        Programme__c prog = TestDataFactory.createProgramme(campus.Id, 'B.Tech AI', 'BTAI', 2, 2, 2, true);
        String quota = TestDataFactory.getValidQuota();

        // Insert 4 applicants and applications individually with scores 80, 81, 82, 83
        for (Integer i = 0; i < 4; i++) {
            Contact c = TestDataFactory.createApplicants(1, true)[0];
            TestDataFactory.createApplications(
                prog.Id, new List<Contact>{ c }, quota, 'Submitted', 80 + i, true
            );
        }

        Test.startTest();
        Id jobId = MeritListController.enqueueForProgramme(prog.Id);
        Test.stopTest(); // Forces async Queueable & Platform Event Trigger to execute synchronously

        System.assertNotEquals(null, jobId, 'Queueable job ID should be returned.');

        List<Application__c> rankedApps = [
            SELECT Id, Entrance_Score__c, Merit_Rank__c, Status__c, Offer_Deadline__c
            FROM Application__c
            WHERE Programme__c = :prog.Id
            ORDER BY Merit_Rank__c ASC
        ];

        System.assertEquals(4, rankedApps.size(), 'All 4 applications should be ranked.');
        System.assertEquals(1, rankedApps[0].Merit_Rank__c, 'Highest scorer (83) should get Rank 1.');
        System.assertEquals('Offered', rankedApps[0].Status__c, 'Rank 1 should be Offered.');
        System.assertEquals(Date.today().addDays(7), rankedApps[0].Offer_Deadline__c, 'Offer deadline should be +7 days.');
        System.assertEquals('Offered', rankedApps[1].Status__c, 'Rank 2 should be Offered.');
        System.assertEquals('Submitted', rankedApps[2].Status__c, 'Rank 3 exceeds 2-seat cap and stays in pool.');
    }
}