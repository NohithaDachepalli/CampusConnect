import { LightningElement, api } from 'lwc';

export default class StudentCard extends LightningElement {
    @api student;
    @api isSelected = false;

    get badgeClass() {
        const cgpa = Number(this.student?.cgpa || 0);
        if (cgpa >= 8.0) {
            return 'cgpa-badge cgpa-green';
        }
        if (cgpa >= 6.5) {
            return 'cgpa-badge cgpa-amber';
        }
        return 'cgpa-badge cgpa-grey';
    }

    handleCheckboxChange(event) {
        const checked = event.target.checked;
        this.dispatchEvent(
            new CustomEvent('shortlisttoggle', {
                detail: {
                    contactId: this.student.contactId,
                    selected: checked
                }
            })
        );
    }
}