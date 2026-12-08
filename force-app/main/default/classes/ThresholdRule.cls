public abstract class ThresholdRule implements IEligibilityRule {
    protected Eligibility_Rule__mdt config;
    protected Decimal threshold;

    public virtual void configure(Eligibility_Rule__mdt config) {
        this.config = config;
        this.threshold = (config != null && config.Threshold_Value__c != null) ? config.Threshold_Value__c : 0;
    }

    protected Boolean meetsMinimum(Decimal actualValue) {
        return actualValue != null && actualValue >= this.threshold;
    }

    protected Boolean withinMaximum(Decimal actualValue) {
        return actualValue != null && actualValue <= this.threshold;
    }

    public abstract EligibilityResult evaluate(EligibilityContext ctx);
}