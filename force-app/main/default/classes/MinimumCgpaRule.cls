public class MinimumCgpaRule extends ThresholdRule {
    public override EligibilityResult evaluate(EligibilityContext ctx) {
        EligibilityResult res = new EligibilityResult();
        Contact student = ctx.getApplicant();
        Placement_Drive__c drive = ctx.getDrive();
        Decimal minCgpa = (drive != null && drive.Minimum_CGPA__c != null) ? drive.Minimum_CGPA__c : this.threshold;
        if (student == null || student.CGPA__c == null || student.CGPA__c < minCgpa) {
            res.addFailure('Student CGPA (' + (student != null ? String.valueOf(student.CGPA__c) : 'null') + ') is below minimum ' + minCgpa + '.');
        }
        return res;
    }
}