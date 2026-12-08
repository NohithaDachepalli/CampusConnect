public with sharing class OfferLetterExtension {
    private final ApexPages.StandardController stdController;
    public Application__c application { get; private set; }
    public Boolean isOffered { get; private set; }

    public OfferLetterExtension(ApexPages.StandardController controller) {
        this.stdController = controller;
        Id appId = controller.getId();

        if (appId != null) {
            Map<String, Schema.SObjectField> appFields = Schema.SObjectType.Application__c.fields.getMap();
            String extraFields = appFields.containsKey('scholarship_amount__c') ? ', Scholarship_Amount__c' : '';

            String soql =
                'SELECT Id, Name, Status__c, Quota__c, Offer_Deadline__c' + extraFields + ', ' +
                'Applicant__r.Name, Applicant__r.Email, Applicant__r.Phone, ' +
                'Applicant__r.MailingStreet, Applicant__r.MailingCity, ' +
                'Applicant__r.MailingState, Applicant__r.MailingPostalCode, Applicant__r.MailingCountry, ' +
                'Programme__r.Name, Programme__r.Programme_Code__c, Programme__r.Annual_Fee__c, ' +
                'Programme__r.Campus_R__r.Name ' +
                'FROM Application__c WHERE Id = :appId LIMIT 1';

            this.application = (Application__c) Database.query(soql);
            this.isOffered = (this.application.Status__c == 'Offered');
        } else {
            this.isOffered = false;
        }

        if (!this.isOffered) {
            ApexPages.addMessage(new ApexPages.Message(
                ApexPages.Severity.ERROR,
                'Offer Letter can only be generated when Application Status is Offered.'
            ));
        }
    }

    public Decimal getAnnualFee() {
        return (application != null && application.Programme__r != null && application.Programme__r.Annual_Fee__c != null)
            ? application.Programme__r.Annual_Fee__c : 0;
    }

    public Decimal getScholarshipAmount() {
        if (application == null) return 0;

        Map<String, Object> populated = application.getPopulatedFieldsAsMap();
        if (populated.containsKey('Scholarship_Amount__c') && populated.get('Scholarship_Amount__c') != null) {
            return (Decimal) populated.get('Scholarship_Amount__c');
        }

        Map<String, Schema.SObjectField> schFields = Schema.SObjectType.Scholarship__c.fields.getMap();
        String amountFieldApi = null;
        for (String candidate : new List<String>{ 'scholarship_amount__c', 'approved_amount__c', 'sanctioned_amount__c', 'award_amount__c', 'fee_waiver_amount__c' }) {
            if (schFields.containsKey(candidate)) {
                amountFieldApi = schFields.get(candidate).getDescribe().getName();
                break;
            }
        }

        if (amountFieldApi != null && schFields.containsKey('application__c')) {
            Id appId = application.Id;
            String soql = 'SELECT ' + amountFieldApi + ' FROM Scholarship__c WHERE Application__c = :appId';
            if (schFields.containsKey('status__c')) {
                soql += ' AND Status__c = \'Approved\'';
            }
            Decimal total = 0;
            for (SObject sch : Database.query(soql)) {
                Decimal amt = (Decimal) sch.get(amountFieldApi);
                if (amt != null) total += amt;
            }
            return total;
        }

        return 0;
    }

    public Decimal getNetFee() {
        return Math.max(0, getAnnualFee() - getScholarshipAmount());
    }

    @AuraEnabled
    public static Id generateAndSaveOfferPdf(Id applicationId) {
        Application__c app = [
            SELECT Id, Name, Status__c
            FROM Application__c
            WHERE Id = :applicationId
            LIMIT 1
        ];

        if (app.Status__c != 'Offered') {
            throw new AuraHandledException('Offer Letter can only be generated when Application Status is Offered.');
        }

        PageReference pdfPage = Page.OfferLetter;
        pdfPage.getParameters().put('id', app.Id);
        Blob pdfBlob = Test.isRunningTest() ? Blob.valueOf('Sample Offer Letter PDF') : pdfPage.getContentAsPDF();

        ContentVersion cv = new ContentVersion();
        cv.Title = 'Offer_Letter_' + app.Name;
        cv.PathOnClient = 'Offer_Letter_' + app.Name + '.pdf';
        cv.VersionData = pdfBlob;
        cv.FirstPublishLocationId = app.Id;
        insert cv;

        return cv.Id;
    }
}