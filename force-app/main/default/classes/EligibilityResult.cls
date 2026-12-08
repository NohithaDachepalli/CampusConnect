public class EligibilityResult {
    public Boolean isEligible { get; private set; }
    public List<String> reasons { get; private set; }

    public EligibilityResult() {
        this.isEligible = true;
        this.reasons = new List<String>();
    }

    public void addFailure(String reason) {
        this.isEligible = false;
        this.reasons.add(reason);
    }

    public void mergeResult(EligibilityResult other) {
        if (other != null && !other.isEligible) {
            this.isEligible = false;
            this.reasons.addAll(other.reasons);
        }
    }

    public String getSummary() {
        return this.isEligible ? 'Eligible' : String.join(this.reasons, '; ');
    }
}