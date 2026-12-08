@isTest
private class OfferLetterExtensionTest {
    @isTest
    static void testOfferedAndNonOfferedPaths() {
        Campus__c campus = TestDataFactory.createCampus('Central Campus', 'CC', true);
        Programme__c prog = TestDataFactory.createProgramme(campus.Id, 'B.Tech Data Science', 'BTDS', 5, 2, 2, true);
        String quota = TestDataFactory.getValidQuota();

        // Insert individually to avoid batch-level Flow formula collisions
        Contact c1 = TestDataFactory.createApplicants(1, true)[0];
        Contact c2 = TestDataFactory.createApplicants(1, true)[0];

        Application__c offeredApp = TestDataFactory.createApplications(
            prog.Id, new List<Contact>{ c1 }, quota, 'Submitted', 90, true
        )[0];
        offeredApp.Status__c = 'Offered';
        offeredApp.Offer_Deadline__c = Date.today().addDays(7);
        update offeredApp;

        Application__c submittedApp = TestDataFactory.createApplications(
            prog.Id, new List<Contact>{ c2 }, quota, 'Submitted', 75, true
        )[0];

        Test.startTest();
        // 1. Offered Application path
        ApexPages.StandardController offeredSc = new ApexPages.StandardController(offeredApp);
        OfferLetterExtension offeredExt = new OfferLetterExtension(offeredSc);
        Decimal annual = offeredExt.getAnnualFee();
        Decimal sch = offeredExt.getScholarshipAmount();
        Decimal net = offeredExt.getNetFee();
        Id contentVersionId = OfferLetterExtension.generateAndSaveOfferPdf(offeredApp.Id);

        // 2. Non-Offered Application guard path
        ApexPages.StandardController nonOfferedSc = new ApexPages.StandardController(submittedApp);
        OfferLetterExtension nonOfferedExt = new OfferLetterExtension(nonOfferedSc);
        Boolean blockedPdfSave = false;
        try {
            OfferLetterExtension.generateAndSaveOfferPdf(submittedApp.Id);
        } catch (AuraHandledException ex) {
            blockedPdfSave = true;
        }
        Test.stopTest();

        System.assertEquals(true, offeredExt.isOffered, 'Offered application should set isOffered = true.');
        System.assertEquals(150000, annual, 'Annual fee should match Programme__c.Annual_Fee__c.');
        System.assertEquals(annual - sch, net, 'Net fee should equal Annual Fee minus Scholarship.');
        System.assertNotEquals(null, contentVersionId, 'ContentVersion PDF should be saved.');
        System.assertEquals(false, nonOfferedExt.isOffered, 'Non-offered application should set isOffered = false.');
        System.assertEquals(true, blockedPdfSave, 'PDF save for non-offered status should throw AuraHandledException.');
    }
}