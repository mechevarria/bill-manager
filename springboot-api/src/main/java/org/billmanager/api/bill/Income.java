package org.billmanager.api.bill;

import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;

import java.util.Date;

import jakarta.persistence.Column;
import jakarta.persistence.Id;
import jakarta.persistence.ManyToOne;

import org.hibernate.annotations.UpdateTimestamp;

import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

@Entity
@Getter
@Setter
@NoArgsConstructor
public class Income implements java.io.Serializable {
    private static final long serialVersionUID = 1L;

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(unique = true)
    private long id;

    private String owner;
    private String description;
    private Double amount = 0.00;
    private Date incomeDate;
    private String month;
    private String year;

    // 'shared' (counts toward the income ratio that splits shared expenses) or 'personal'
    // (added to the owner's total only, e.g. a reimbursement for a personal expense).
    // The column default backfills existing rows with 'shared' when Hibernate adds the column.
    @Column(nullable = false, columnDefinition = "varchar(16) not null default 'shared'")
    private String type = "shared";

    @UpdateTimestamp
    private Date lastUpdated;

    @ManyToOne
    private Bill bill;
}
