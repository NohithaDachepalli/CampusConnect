public class InternationalDocumentRule extends ThresholdRule {
    public override EligibilityResult evaluate(EligibilityContext ctx) {
        EligibilityResult res = new EligibilityResult();
        Application__c app = ctx.getApplication();
        if (app != null && app.RecordType != null && app.RecordType.DeveloperName == 'International') {
            if (ctx.getVerifiedDocumentCount() < Integer.valueOf(this.threshold)) {
                res.addFailure('International applicant requires at least ' + Integer.valueOf(this.threshold) + ' verified documents.');
            }
        }
        return res;
    }
}