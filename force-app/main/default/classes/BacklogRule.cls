public class BacklogRule extends ThresholdRule {
    public override EligibilityResult evaluate(EligibilityContext ctx) {
        EligibilityResult res = new EligibilityResult();
        Contact student = ctx.getApplicant();
        Decimal backlogs = (student != null && student.Active_Backlogs__c != null) ? student.Active_Backlogs__c : 0;
        if (!withinMaximum(backlogs)) {
            res.addFailure('Active backlogs (' + backlogs + ') exceed maximum allowed (' + this.threshold + ').');
        }
        return res;
    }
}