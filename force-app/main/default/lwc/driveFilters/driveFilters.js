import { LightningElement, wire } from 'lwc';
import { publish, MessageContext } from 'lightning/messageService';
import DRIVE_FILTER_CHANNEL from '@salesforce/messageChannel/DriveFilterChannel__c';

export default class DriveFilters extends LightningElement {
    selectedProgramme = 'All';
    minCgpa = 0;

    @wire(MessageContext)
    messageContext;

    get programmeOptions() {
        return [
            { label: 'All Programmes', value: 'All' },
            { label: 'B.Tech CSE', value: 'CSE' },
            { label: 'B.Tech AI', value: 'AI' },
            { label: 'B.Tech Data Science', value: 'Data Science' },
            { label: 'B.Tech ECE', value: 'ECE' },
            { label: 'B.Tech IT', value: 'IT' }
        ];
    }

    handleProgrammeChange(event) {
        this.selectedProgramme = event.detail.value;
        this.publishFilters();
    }

    handleCgpaChange(event) {
        const val = parseFloat(event.target.value);
        this.minCgpa = Number.isNaN(val) ? 0 : val;
        this.publishFilters();
    }

    handleReset() {
        this.selectedProgramme = 'All';
        this.minCgpa = 0;
        this.publishFilters();
    }

    publishFilters() {
        publish(this.messageContext, DRIVE_FILTER_CHANNEL, {
            programme: this.selectedProgramme,
            minCgpa: this.minCgpa
        });
    }
}