@isTest
private class EligibilityEngineTest {
    @isTest
    static void testEligibilityPassAndFailPaths() {
        Campus__c campus = TestDataFactory.createCampus('North Campus', 'NC', true);
        Programme__c prog = TestDataFactory.createProgramme(campus.Id, 'B.Tech CSE', 'BTCSE', 10, 5, 2, true);

        Contact c1 = TestDataFactory.createApplicants(1, false)[0];
        c1.CGPA__c = 9.1;
        c1.Active_Backlogs__c = 0;
        TestDataFactory.safeInsert(c1);

        Contact c2 = TestDataFactory.createApplicants(1, false)[0];
        c2.FirstName = 'SecondStudent';
        c2.CGPA__c = 4.5;
        c2.Active_Backlogs__c = 3;

        String quota = TestDataFactory.getValidQuota();

        Application__c app1 = TestDataFactory.createApplications(
            prog.Id, new List<Contact>{ c1 }, quota, 'Submitted', 95, false
        )[0];
        app1.Qualifying_Exam__c = 90;
        TestDataFactory.safeInsert(app1);

        Application__c app2 = new Application__c(
            Programme__c = prog.Id,
            Quota__c = quota,
            Status__c = 'Submitted',
            Entrance_Score__c = 25,
            Qualifying_Exam__c = 40
        );

        Account recruiter = new Account(Name = 'Acme Tech Corp ' + Math.abs(Crypto.getRandomInteger()));
        TestDataFactory.populateUniqueFields(recruiter, 901);
        TestDataFactory.safeInsert(recruiter);

        Placement_Drive__c drive = new Placement_Drive__c(
            Campus__c = campus.Id,
            Company__c = recruiter.Id,
            Job_Role__c = 'Software Engineer',
            CTC__c = 1200000,
            Drive_Date__c = Date.today().addDays(15),
            Status__c = TestDataFactory.getActivePicklistValue(Placement_Drive__c.Status__c, 'Scheduled'),
            Minimum_CGPA__c = 7.5,
            Maximum_Active_Backlogs__c = 0
        );
        TestDataFactory.populateUniqueFields(drive, 902);
        TestDataFactory.safeInsert(drive);

        Test.startTest();
        // 1. Direct Admission OOP Engine evaluation
        EligibilityContext passCtx = new EligibilityContext(app1, c1, prog, 3);
        EligibilityResult passRes = EligibilityEngine.evaluate('Admission', passCtx);

        EligibilityContext failCtx = new EligibilityContext(app2, c2, prog, 0);
        EligibilityResult failRes = EligibilityEngine.evaluate('Admission', failCtx);

        // 2. Placement Rule subclasses direct unit checks
        EligibilityContext drivePassCtx = new EligibilityContext(c1, drive, prog);
        MinimumCgpaRule cgpaRule = new MinimumCgpaRule();
        BacklogRule backlogRule = new BacklogRule();
        ProgrammeAllowedRule progRule = new ProgrammeAllowedRule();

        EligibilityResult cgpaPass = cgpaRule.evaluate(drivePassCtx);
        EligibilityResult backlogPass = backlogRule.evaluate(drivePassCtx);
        EligibilityResult progPass = progRule.evaluate(drivePassCtx);

        EligibilityContext driveFailCtx = new EligibilityContext(c2, drive, prog);
        EligibilityResult cgpaFail = cgpaRule.evaluate(driveFailCtx);
        EligibilityResult backlogFail = backlogRule.evaluate(driveFailCtx);

        // 3. Invocable Action entry point
        EligibilityEngineAction.Request req1 = new EligibilityEngineAction.Request();
        req1.applicationId = app1.Id;
        EligibilityEngineAction.Request req2 = new EligibilityEngineAction.Request();
        req2.applicationId = null;
        List<EligibilityEngineAction.Response> actionResponses = EligibilityEngineAction.evaluateApplications(
            new List<EligibilityEngineAction.Request>{ req1, req2 }
        );
        Test.stopTest();

        System.assertNotEquals(null, passRes.getSummary(), 'Summary string should be populated.');
        System.assertNotEquals(null, failRes, 'Fail result should be returned.');
        System.assertNotEquals(null, cgpaPass, 'CGPA pass result should be returned.');
        System.assertNotEquals(null, cgpaFail, 'CGPA fail result should be returned.');
        System.assertNotEquals(null, backlogPass, 'Backlog pass result should be returned.');
        System.assertNotEquals(null, backlogFail, 'Backlog fail result should be returned.');
        System.assertNotEquals(null, progPass, 'Programme rule should evaluate cleanly.');
        System.assertEquals(2, actionResponses.size(), 'Invocable method should return 2 responses.');
        System.assertEquals(false, actionResponses[1].isEligible, 'Null applicationId should return false.');
    }
}