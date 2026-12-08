public class AgeLimitRule extends ThresholdRule {
    public override EligibilityResult evaluate(EligibilityContext ctx) {
        EligibilityResult res = new EligibilityResult();
        Contact student = ctx.getApplicant();
        if (student == null || student.Birthdate == null) {
            res.addFailure('Applicant birthdate is missing for age verification.');
            return res;
        }
        Date cutoff = Date.newInstance(Date.today().year(), 7, 1);
        Integer age = cutoff.year() - student.Birthdate.year();
        if (cutoff < student.Birthdate.addYears(age)) {
            age--;
        }
        if (age < 17 || age > 25) {
            res.addFailure('Applicant age on 1 July (' + age + ') must be between 17 and 25.');
        }
        return res;
    }
}