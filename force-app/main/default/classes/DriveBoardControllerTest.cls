@isTest
private class DriveBoardControllerTest {
    @isTest
    static void testGetEligibleStudentsAndShortlist() {
        Campus__c campus = TestDataFactory.createCampus('Placement Campus', 'PC', true);
        Programme__c prog = TestDataFactory.createProgramme(campus.Id, 'B.Tech CSE', 'BTCSE', 10, 5, 2, true);

        Contact eligibleStu = TestDataFactory.createApplicants(1, false)[0];
        eligibleStu.CGPA__c = 8.9;
        eligibleStu.Active_Backlogs__c = 0;
        TestDataFactory.safeInsert(eligibleStu);

        Contact ineligibleStu = TestDataFactory.createApplicants(1, false)[0];
        ineligibleStu.CGPA__c = 5.2;
        ineligibleStu.Active_Backlogs__c = 3;
        TestDataFactory.safeInsert(ineligibleStu);

        Account recruiter = new Account(Name = 'Global Tech ' + Math.abs(Crypto.getRandomInteger()));
        TestDataFactory.populateUniqueFields(recruiter, 950);
        TestDataFactory.safeInsert(recruiter);

        Placement_Drive__c drive = new Placement_Drive__c(
            Campus__c = campus.Id,
            Company__c = recruiter.Id,
            Job_Role__c = 'Product Engineer',
            CTC__c = 1500000,
            Drive_Date__c = Date.today().addDays(10),
            Status__c = TestDataFactory.getActivePicklistValue(Placement_Drive__c.Status__c, 'Scheduled'),
            Minimum_CGPA__c = 7.5,
            Maximum_Active_Backlogs__c = 0
        );
        TestDataFactory.populateUniqueFields(drive, 951);
        TestDataFactory.safeInsert(drive);

        Test.startTest();
        List<DriveBoardController.EligibleStudentWrapper> eligible =
            DriveBoardController.getEligibleStudents(drive.Id);

        Integer shortlistedCount = DriveBoardController.shortlistStudents(
            drive.Id, new List<Id>{ eligibleStu.Id }
        );
        Test.stopTest();

        System.assertEquals(1, eligible.size(), 'Only the eligible student should be returned.');
        System.assertEquals('green', eligible[0].badgeVariant, 'CGPA >= 8.0 should map to green badge.');
        System.assertEquals(1, shortlistedCount, '1 student should be shortlisted.');
    }
}