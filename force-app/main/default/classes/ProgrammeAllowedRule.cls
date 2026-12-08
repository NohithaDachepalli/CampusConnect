public class ProgrammeAllowedRule extends ThresholdRule {
    public override EligibilityResult evaluate(EligibilityContext ctx) {
        EligibilityResult res = new EligibilityResult();
        Programme__c prog = ctx.getProgramme();

        if (this.config != null && String.isNotBlank(this.config.Programme_Code__c) && prog != null) {
            Set<String> allowed = new Set<String>(this.config.Programme_Code__c.split(','));
            if (!allowed.contains(prog.Name) && !allowed.contains(prog.Programme_Code__c)) {
                res.addFailure('Programme ' + prog.Name + ' is not eligible for this placement drive.');
            }
        }
        return res;
    }
}