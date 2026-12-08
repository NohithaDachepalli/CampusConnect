public class EntranceScoreRule extends ThresholdRule {
    public override EligibilityResult evaluate(EligibilityContext ctx) {
        EligibilityResult res = new EligibilityResult();
        Application__c app = ctx.getApplication();
        Decimal score = app != null ? app.Entrance_Score__c : null;
        if (!meetsMinimum(score)) {
            res.addFailure('Entrance score (' + score + ') is below threshold ' + this.threshold + '.');
        }
        return res;
    }
}