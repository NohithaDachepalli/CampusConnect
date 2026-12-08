public class EligibilityContext {
    private Application__c application;
    private Contact applicant;
    private Programme__c programme;
    private Drive_Application__c driveApplication;
    private Placement_Drive__c drive;
    private Integer verifiedDocumentCount;

    public EligibilityContext(Application__c app, Contact student, Programme__c prog, Integer verifiedDocs) {
        this.application = app;
        this.applicant = student;
        this.programme = prog;
        this.verifiedDocumentCount = verifiedDocs != null ? verifiedDocs : 0;
    }

    public EligibilityContext(Drive_Application__c driveApp, Contact student, Placement_Drive__c placementDrive, Programme__c prog) {
        this.driveApplication = driveApp;
        this.applicant = student;
        this.drive = placementDrive;
        this.programme = prog;
        this.verifiedDocumentCount = 0;
    }

    // Overloaded 3-argument constructor for Placement Drive eligibility rules
    public EligibilityContext(Contact student, Placement_Drive__c placementDrive, Programme__c prog) {
        this.applicant = student;
        this.drive = placementDrive;
        this.programme = prog;
        this.verifiedDocumentCount = 0;
    }

    public Application__c getApplication() { return this.application; }
    public Contact getApplicant() { return this.applicant; }
    public Programme__c getProgramme() { return this.programme; }
    public Drive_Application__c getDriveApplication() { return this.driveApplication; }
    public Placement_Drive__c getDrive() { return this.drive; }
    public Integer getVerifiedDocumentCount() { return this.verifiedDocumentCount; }
}