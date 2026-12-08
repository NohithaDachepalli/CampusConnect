public interface IEligibilityRule {
    void configure(Eligibility_Rule__mdt config);
    EligibilityResult evaluate(EligibilityContext ctx);
}