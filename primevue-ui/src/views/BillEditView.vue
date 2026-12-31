<script setup lang="ts">
import Card from 'primevue/card'
import { computed, nextTick, onMounted, ref, watch } from 'vue'
import Tooltip from 'primevue/tooltip'

const vTooltip = Tooltip
import { useRoute, useRouter } from 'vue-router'
import Button from 'primevue/button'
import Toolbar from 'primevue/toolbar'
import InputText from 'primevue/inputtext'
import InputNumber from 'primevue/inputnumber'
import Select from 'primevue/select'
import ToggleSwitch from 'primevue/toggleswitch'
import Message from 'primevue/message'
import ProgressSpinner from 'primevue/progressspinner'
import DataTable from 'primevue/datatable'
import Column from 'primevue/column'
import { useConfirm } from 'primevue/useconfirm'
import { getBill, updateBill } from '@/services/billService'
import { useDefaultsStore } from '@/stores/defaults'
import { useNotify } from '@/composables/useNotify'
import type { Bill, Detail, Expense, Income, IncomeType, Owner } from '@/types/api'
import DetailsDialog from '@/components/DetailsDialog.vue'
import { ownerColor, ownerHighlight, ownerRowStyle } from '@/utils/ownerColors'

const route = useRoute()
const router = useRouter()
const notify = useNotify()
const confirm = useConfirm()
const defaultsStore = useDefaultsStore()

const bill = ref<Bill | null>(null)
const loading = ref(false)
const saving = ref(false)
const error = ref<string | null>(null)

const owners = computed<Owner[]>(() => defaultsStore.defaults?.owners ?? [])
const owner1 = computed<Owner | null>(() => owners.value[0] ?? null)
const owner2 = computed<Owner | null>(() => owners.value[1] ?? null)
const ownerOptions = computed(() =>
  owners.value.map((o) => ({ label: o.label, value: o.name })),
)

const owner1Color = computed(() => ownerColor(owner1.value?.color))
const owner2Color = computed(() => ownerColor(owner2.value?.color))
const owner1ColBg = computed(() => ownerHighlight(owner1.value?.color))
const owner2ColBg = computed(() => ownerHighlight(owner2.value?.color))

// Whole percents that always add up to 100
const splitPercent = computed(() => {
  const s = summaryResult.value
  if (!s || s.totalSharedIncome <= 0) return null
  const first = Math.round(s.incomePercent1 * 100)
  return { owner1: first, owner2: 100 - first }
})

interface BarSegment { width: number; color: string; tip: string }

function toSegments(parts: { amount: number; color: string; label: string }[]): BarSegment[] {
  const total = parts.reduce((acc, p) => acc + p.amount, 0)
  if (total <= 0) return []
  return parts
    .filter((p) => p.amount > 0)
    .map((p) => {
      const width = (p.amount / total) * 100
      return { width, color: p.color, tip: `${p.label}: ${fmt(p.amount)} (${width.toFixed(0)}%)` }
    })
}

// Who actually paid the bills
const paidBar = computed<BarSegment[]>(() => {
  const s = summaryResult.value
  if (!s) return []
  return toSegments([
    { amount: s.owner1Paid, color: owner1Color.value, label: `${owner1.value?.label} paid` },
    { amount: s.owner2Paid, color: owner2Color.value, label: `${owner2.value?.label} paid` },
  ])
})

// Payer's segment + transfer = payer's fair share; the rest is the receiver's fair share
const balanceBar = computed<BarSegment[]>(() => {
  const s = summaryResult.value
  if (!s) return []
  const owner1Owes = s.owner1Owe > 0
  const label1 = owner1.value?.label
  const label2 = owner2.value?.label
  return toSegments([
    {
      amount: owner1Owes ? s.owner1Paid : s.owner1Due,
      color: owner1Color.value,
      label: `${label1} ${owner1Owes ? 'already paid' : 'fair share'}`,
    },
    {
      amount: Math.abs(s.owner1Owe),
      color: ownerColor('success'),
      label: owner1Owes ? `${label1} pays ${label2}` : `${label2} pays ${label1}`,
    },
    {
      amount: owner1Owes ? s.owner2Due : s.owner2Paid,
      color: owner2Color.value,
      label: `${label2} ${owner1Owes || s.owner1Owe === 0 ? 'fair share' : 'already paid'}`,
    },
  ])
})

const barLabel = (segments: BarSegment[]) => segments.map((b) => b.tip).join(', ')

function balanceView(owe: number) {
  if (owe > 0) return { label: 'Owes', amountClass: 'amount-negative' }
  if (owe < 0) return { label: 'Gets back', amountClass: 'amount-positive' }
  return { label: 'Settled', amountClass: 'amount-neutral' }
}

function rowStyleForOwner(ownerName: string): Record<string, string> {
  return ownerRowStyle(owners.value.find((o) => o.name === ownerName)?.color)
}

function incomeRowStyle(income: Income) { return rowStyleForOwner(income.owner) }
function expenseRowStyle(expense: Expense) { return rowStyleForOwner(expense.paid) }

const round = (n: number) => Math.round(n * 100) / 100

const incomeTypeOptions: { label: string; value: IncomeType }[] = [
  { label: 'Shared', value: 'shared' },
  { label: 'Personal', value: 'personal' },
]

// Only 'shared' and 'personal' are valid; anything else (missing on older data/API) becomes 'shared'.
function normalizeIncomeTypes(b: Bill): Bill {
  for (const i of b.incomes) {
    if (i.type !== 'personal') i.type = 'shared'
  }
  return b
}

function sumIncomeFor(name: string, type: IncomeType, incomes: Income[]): number {
  return incomes
    .filter((i) => i.owner === name && i.type === type)
    .reduce((acc, i) => acc + (i.amount ?? 0), 0)
}

// Sum personal portion for an owner from expenses with hasDetails. Side
// effect: normalizes expense.amount to sum of its details (matches Angular).
function sumPersonalFor(name: string, expenses: Expense[]): number {
  let total = 0
  for (const e of expenses) {
    if (!e.hasDetails) continue
    let detailTotal = 0
    for (const d of e.details ?? []) {
      if (d.personal === name) total += d.amount ?? 0
      detailTotal += d.amount ?? 0
    }
    e.amount = round(detailTotal)
  }
  return round(total)
}

function sumPaidBy(name: string, expenses: Expense[]): number {
  return expenses.filter((e) => e.paid === name).reduce((acc, e) => acc + (e.amount ?? 0), 0)
}

interface Summary {
  owner1SharedIncome: number
  owner2SharedIncome: number
  totalSharedIncome: number
  owner1PersonalIncome: number
  owner2PersonalIncome: number
  totalPersonalIncome: number
  /** Shared + personal income */
  owner1Income: number
  owner2Income: number
  totalIncome: number
  incomePercent1: number
  incomePercent2: number
  owner1Personal: number
  owner2Personal: number
  totalPersonal: number
  totalExpense: number
  totalShared: number
  owner1Shared: number
  owner2Shared: number
  owner1Due: number
  owner2Due: number
  owner1Paid: number
  owner2Paid: number
  owner1Owe: number
  owner2Owe: number
  percentText: string
  settlement: string
}

const summaryResult = ref<Summary | null>(null)
const calcStale = ref(false)
let calculating = false

watch(
  () => bill.value,
  () => {
    if (!calculating && summaryResult.value !== null) calcStale.value = true
  },
  { deep: true },
)

function computeSummary(): Summary | null {
  if (!bill.value || !owner1.value || !owner2.value) return null
  const b = bill.value
  const o1 = owner1.value
  const o2 = owner2.value

  // Only shared income sets the split ratio; personal income just adds to each owner's total.
  const owner1SharedIncome = sumIncomeFor(o1.name, 'shared', b.incomes)
  const owner2SharedIncome = sumIncomeFor(o2.name, 'shared', b.incomes)
  const totalSharedIncome = owner1SharedIncome + owner2SharedIncome

  const owner1PersonalIncome = sumIncomeFor(o1.name, 'personal', b.incomes)
  const owner2PersonalIncome = sumIncomeFor(o2.name, 'personal', b.incomes)
  const totalPersonalIncome = owner1PersonalIncome + owner2PersonalIncome

  const owner1Income = owner1SharedIncome + owner1PersonalIncome
  const owner2Income = owner2SharedIncome + owner2PersonalIncome
  const totalIncome = owner1Income + owner2Income

  const owner1Personal = sumPersonalFor(o1.name, b.expenses)
  const owner2Personal = sumPersonalFor(o2.name, b.expenses)
  const totalPersonal = owner1Personal + owner2Personal

  const totalExpense = b.expenses.reduce((acc, e) => acc + (e.amount ?? 0), 0)
  const totalShared = totalExpense - totalPersonal

  const p1 = totalSharedIncome > 0 ? owner1SharedIncome / totalSharedIncome : 0
  const p2 = totalSharedIncome > 0 ? owner2SharedIncome / totalSharedIncome : 0
  const owner1Shared = p1 * totalShared
  const owner2Shared = p2 * totalShared

  const owner1Due = owner1Personal + owner1Shared
  const owner2Due = owner2Personal + owner2Shared

  const owner1Paid = sumPaidBy(o1.name, b.expenses)
  const owner2Paid = sumPaidBy(o2.name, b.expenses)

  const owner1Owe = round(owner1Personal + owner1Shared - owner1Paid)
  const owner2Owe = round(owner2Personal + owner2Shared - owner2Paid)

  const percentText = `${o1.label} has ${(p1 * 100).toFixed(0)}% and ${o2.label} has ${(p2 * 100).toFixed(0)}% of monthly income`

  let settlement: string
  if (owner1Owe < owner2Owe) {
    settlement = `${o2.label} owes ${o1.label} ${fmt(Math.abs(round(owner2Owe)))}`
  } else if (owner2Owe < owner1Owe) {
    settlement = `${o1.label} owes ${o2.label} ${fmt(Math.abs(round(owner1Owe)))}`
  } else {
    settlement = 'Settled'
  }

  return {
    owner1SharedIncome,
    owner2SharedIncome,
    totalSharedIncome,
    owner1PersonalIncome,
    owner2PersonalIncome,
    totalPersonalIncome,
    owner1Income,
    owner2Income,
    totalIncome,
    incomePercent1: p1,
    incomePercent2: p2,
    owner1Personal,
    owner2Personal,
    totalPersonal,
    totalExpense,
    totalShared,
    owner1Shared,
    owner2Shared,
    owner1Due,
    owner2Due,
    owner1Paid,
    owner2Paid,
    owner1Owe,
    owner2Owe,
    percentText,
    settlement,
  }
}

async function load() {
  const id = Number(route.params.id)
  if (Number.isNaN(id)) {
    error.value = 'Invalid bill id'
    return
  }
  loading.value = true
  error.value = null
  try {
    await defaultsStore.load()
    calculating = true
    bill.value = normalizeIncomeTypes(await getBill(id))
    if (!history.state?.isNew) {
      const s = computeSummary()
      if (s) summaryResult.value = s
    }
    nextTick(() => { calculating = false })
  } catch (e) {
    calculating = false
    error.value = e instanceof Error ? e.message : String(e)
  } finally {
    loading.value = false
  }
}

onMounted(load)

function addIncome() {
  if (!bill.value || !owner1.value) return
  bill.value.incomes.unshift({
    id: 0,
    owner: owner1.value.name,
    description: '',
    amount: 0,
    type: 'shared',
  } as unknown as Income)
  nextTick(() => document.getElementById('income-section')?.scrollIntoView({ behavior: 'smooth', block: 'start' }))
}

function addExpense() {
  if (!bill.value || !owner1.value) return
  bill.value.expenses.unshift({
    id: 0,
    name: '',
    amount: 0,
    paid: owner1.value.name,
    hasDetails: false,
    details: [],
  } as unknown as Expense)
  nextTick(() => document.getElementById('expense-section')?.scrollIntoView({ behavior: 'smooth', block: 'start' }))
}

function confirmDeleteIncome(income: Income) {
  if (!bill.value) return
  confirm.require({
    message: `Remove income: ${income.description || '(blank)'} — $${income.amount}?`,
    header: 'Confirm delete',
    icon: 'pi pi-exclamation-triangle',
    acceptProps: { severity: 'danger' },
    accept: () => {
      if (!bill.value) return
      const idx = bill.value.incomes.indexOf(income)
      if (idx !== -1) {
        bill.value.incomes.splice(idx, 1)
        notify.info('Income removed')
      }
    },
  })
}

function confirmDeleteExpense(expense: Expense) {
  if (!bill.value) return
  confirm.require({
    message: `Remove expense: ${expense.name || '(blank)'} — $${expense.amount}?`,
    header: 'Confirm delete',
    icon: 'pi pi-exclamation-triangle',
    acceptProps: { severity: 'danger' },
    accept: () => {
      if (!bill.value) return
      const idx = bill.value.expenses.indexOf(expense)
      if (idx !== -1) {
        bill.value.expenses.splice(idx, 1)
        notify.info('Expense removed')
      }
    },
  })
}

function toggleHasDetails(expense: Expense, next: boolean) {
  expense.hasDetails = next
  if (next && !expense.details) expense.details = []
}

// Details dialog state
const detailsDialogOpen = ref(false)
const editingExpense = ref<Expense | null>(null)

function openDetails(expense: Expense) {
  editingExpense.value = expense
  if (!expense.details) expense.details = []
  detailsDialogOpen.value = true
}

function applyDetails(next: Detail[]) {
  if (editingExpense.value) {
    editingExpense.value.details = next
    editingExpense.value.amount = round(next.reduce((sum, d) => sum + (d.amount ?? 0), 0))
  }
}

async function save() {
  if (!bill.value) return
  saving.value = true
  try {
    const next = normalizeIncomeTypes(await updateBill(bill.value))
    bill.value = next
    notify.success(`Saved ${next.month} ${next.year}`)
  } catch (e) {
    notify.error(e instanceof Error ? e.message : String(e))
  } finally {
    saving.value = false
  }
}

function calculate() {
  calculating = true
  const s = computeSummary()
  if (!s || !bill.value) { calculating = false; return }
  bill.value.owner1Income = s.owner1Income
  bill.value.owner2Income = s.owner2Income
  bill.value.totalIncome = s.totalIncome
  bill.value.owner1Personal = s.owner1Personal
  bill.value.owner2Personal = s.owner2Personal
  bill.value.totalExpense = s.totalExpense
  bill.value.owner1Owe = s.owner1Owe
  bill.value.owner2Owe = s.owner2Owe
  summaryResult.value = s
  calcStale.value = false
  nextTick(() => { calculating = false })
}

function cancel() {
  router.push({ name: 'bills' })
}

function fmt(value: number | null | undefined): string {
  if (value == null) return '—'
  return value.toLocaleString('en-US', { style: 'currency', currency: 'USD' })
}
</script>

<template>
  <!-- Header -->
  <Card class="mb-4">
    <template #title>Editing {{ bill ? `${bill.month} ${bill.year}` : `#${route.params.id}` }}</template>
    <template #content>
      <Toolbar>
        <template #start>
          <div class="flex items-center gap-2">
            <Button label="Add Income" icon="pi pi-plus" outlined :disabled="!bill" @click="addIncome" />
            <Button label="Add Expense" icon="pi pi-plus" outlined :disabled="!bill" @click="addExpense" />
            <Button label="Calculate" icon="pi pi-calculator" outlined :disabled="!bill" @click="calculate" />
          </div>
        </template>
        <template #end>
          <div class="flex items-center gap-2">
            <Button label="Back" icon="pi pi-arrow-left" severity="secondary" text @click="cancel" />
            <Button label="Save" icon="pi pi-check" :loading="saving" :disabled="!bill" @click="save" />
          </div>
        </template>
      </Toolbar>

      <ProgressSpinner v-if="loading" style="width: 2rem; height: 2rem; margin-top: 1rem" />
      <Message v-else-if="error" severity="error" :closable="false" class="mt-4">{{ error }}</Message>
      <Message v-else-if="bill && (!owner1 || !owner2)" severity="warn" :closable="false" class="mt-4">
        System defaults need at least two owners. Visit the Defaults page to configure them.
      </Message>
    </template>
  </Card>

  <template v-if="bill">
    <!-- Calculations -->
    <Card class="mb-4">
      <template #title>
        <div class="flex items-center gap-2">
          Calculations
          <i
            v-if="calcStale"
            v-tooltip.top="'Bill changed — click Calculate to refresh'"
            class="pi pi-refresh stale-icon"
          />
        </div>
      </template>
      <template #content>
        <div v-if="!summaryResult" class="empty-state">
          <i class="pi pi-calculator" />
          <div class="empty-state-title">No calculations yet</div>
          <div>Click <b>Calculate</b> in the toolbar to run.</div>
        </div>
        <template v-else>
          <Message severity="secondary" icon="pi pi-arrow-right-arrow-left" :closable="false" class="mb-4">{{ summaryResult.settlement }}</Message>
          <div class="summary-scroll">
            <table class="summary-grid">
              <thead>
                <tr>
                  <th></th>
                  <th scope="col" :style="{ background: owner1ColBg }">{{ owner1?.label }}</th>
                  <th scope="col" :style="{ background: owner2ColBg }">{{ owner2?.label }}</th>
                  <th scope="col">Total</th>
                </tr>
              </thead>
              <tbody>
                <tr class="calc-group">
                  <th scope="rowgroup">Income</th>
                  <td :style="{ background: owner1ColBg }"></td>
                  <td :style="{ background: owner2ColBg }"></td>
                  <td></td>
                </tr>
                <tr>
                  <th scope="row"><span class="calc-op"></span>Shared income</th>
                  <td :style="{ background: owner1ColBg }">{{ fmt(summaryResult.owner1SharedIncome) }}</td>
                  <td :style="{ background: owner2ColBg }">{{ fmt(summaryResult.owner2SharedIncome) }}</td>
                  <td>{{ fmt(summaryResult.totalSharedIncome) }}</td>
                </tr>
                <tr>
                  <th scope="row"><span class="calc-op">+</span>Personal income</th>
                  <td :style="{ background: owner1ColBg }">{{ fmt(summaryResult.owner1PersonalIncome) }}</td>
                  <td :style="{ background: owner2ColBg }">{{ fmt(summaryResult.owner2PersonalIncome) }}</td>
                  <td>{{ fmt(summaryResult.totalPersonalIncome) }}</td>
                </tr>
                <tr class="calc-subtotal">
                  <th scope="row"><span class="calc-op">=</span>Total income</th>
                  <td :style="{ background: owner1ColBg }">{{ fmt(summaryResult.owner1Income) }}</td>
                  <td :style="{ background: owner2ColBg }">{{ fmt(summaryResult.owner2Income) }}</td>
                  <td>{{ fmt(summaryResult.totalIncome) }}</td>
                </tr>
              </tbody>
              <tbody>
                <tr class="calc-group">
                  <th scope="rowgroup">Expenses</th>
                  <td :style="{ background: owner1ColBg }"></td>
                  <td :style="{ background: owner2ColBg }"></td>
                  <td></td>
                </tr>
                <tr>
                  <th scope="row"><span class="calc-op"></span>Split by shared income</th>
                  <td :style="{ background: owner1ColBg }">{{ splitPercent ? `${splitPercent.owner1}%` : '—' }}</td>
                  <td :style="{ background: owner2ColBg }">{{ splitPercent ? `${splitPercent.owner2}%` : '—' }}</td>
                  <td>
                    <div v-if="splitPercent" class="summary-bar" aria-hidden="true">
                      <div :style="{ width: splitPercent.owner1 + '%', background: owner1Color }" />
                      <div :style="{ width: splitPercent.owner2 + '%', background: owner2Color }" />
                    </div>
                  </td>
                </tr>
                <tr>
                  <th scope="row"><span class="calc-op"></span>Shared expenses</th>
                  <td :style="{ background: owner1ColBg }">{{ fmt(summaryResult.owner1Shared) }}</td>
                  <td :style="{ background: owner2ColBg }">{{ fmt(summaryResult.owner2Shared) }}</td>
                  <td>{{ fmt(summaryResult.totalShared) }}</td>
                </tr>
                <tr>
                  <th scope="row"><span class="calc-op">+</span>Personal expenses</th>
                  <td :style="{ background: owner1ColBg }">{{ fmt(summaryResult.owner1Personal) }}</td>
                  <td :style="{ background: owner2ColBg }">{{ fmt(summaryResult.owner2Personal) }}</td>
                  <td>{{ fmt(summaryResult.totalPersonal) }}</td>
                </tr>
                <tr class="calc-subtotal">
                  <th scope="row"><span class="calc-op">=</span>Fair share</th>
                  <td :style="{ background: owner1ColBg }">{{ fmt(summaryResult.owner1Due) }}</td>
                  <td :style="{ background: owner2ColBg }">{{ fmt(summaryResult.owner2Due) }}</td>
                  <td>{{ fmt(summaryResult.owner1Due + summaryResult.owner2Due) }}</td>
                </tr>
                <tr>
                  <th scope="row"><span class="calc-op">−</span>Already paid</th>
                  <td :style="{ background: owner1ColBg }">{{ fmt(summaryResult.owner1Paid) }}</td>
                  <td :style="{ background: owner2ColBg }">{{ fmt(summaryResult.owner2Paid) }}</td>
                  <td>
                    <div v-if="paidBar.length" class="summary-bar" role="img" :aria-label="barLabel(paidBar)">
                      <div v-for="b in paidBar" :key="b.tip" v-tooltip.top="b.tip" :style="{ width: b.width + '%', background: b.color }" />
                    </div>
                  </td>
                </tr>
                <tr class="calc-balance">
                  <th scope="row"><span class="calc-op">=</span>Balance</th>
                  <td :style="{ background: owner1ColBg }">
                    <div class="text-muted-color">{{ balanceView(summaryResult.owner1Owe).label }}</div>
                    <div :class="balanceView(summaryResult.owner1Owe).amountClass">{{ fmt(Math.abs(summaryResult.owner1Owe)) }}</div>
                  </td>
                  <td :style="{ background: owner2ColBg }">
                    <div class="text-muted-color">{{ balanceView(summaryResult.owner2Owe).label }}</div>
                    <div :class="balanceView(summaryResult.owner2Owe).amountClass">{{ fmt(Math.abs(summaryResult.owner2Owe)) }}</div>
                  </td>
                  <td>
                    <div v-if="balanceBar.length" class="summary-bar" role="img" :aria-label="barLabel(balanceBar)">
                      <div v-for="b in balanceBar" :key="b.tip" v-tooltip.top="b.tip" :style="{ width: b.width + '%', background: b.color }" />
                    </div>
                  </td>
                </tr>
              </tbody>
              <tbody>
                <tr>
                  <th scope="row"><span class="calc-op"></span>Net after fair share</th>
                  <td :style="{ background: owner1ColBg }" :class="summaryResult.owner1Income - summaryResult.owner1Due >= 0 ? 'amount-positive' : 'amount-negative'">{{ fmt(summaryResult.owner1Income - summaryResult.owner1Due) }}</td>
                  <td :style="{ background: owner2ColBg }" :class="summaryResult.owner2Income - summaryResult.owner2Due >= 0 ? 'amount-positive' : 'amount-negative'">{{ fmt(summaryResult.owner2Income - summaryResult.owner2Due) }}</td>
                  <td>{{ fmt(summaryResult.totalIncome - summaryResult.owner1Due - summaryResult.owner2Due) }}</td>
                </tr>
              </tbody>
            </table>
          </div>
        </template>
      </template>
    </Card>

    <!-- Income -->
    <Card id="income-section" class="mb-4">
      <template #title>Income</template>
      <template #content>
        <DataTable :value="bill.incomes" data-key="id" striped-rows :row-style="incomeRowStyle">
          <template #footer>
            <span class="text-muted-color text-sm">{{ bill.incomes.length }} total &mdash; {{ fmt(bill.incomes.reduce((s, i) => s + (i.amount ?? 0), 0)) }}</span>
          </template>
          <template #empty>
            <div class="empty-state">
              <i class="pi pi-wallet" />
              <div class="empty-state-title">No income rows</div>
              <div>Use <b>Add Income</b> in the toolbar to record one.</div>
            </div>
          </template>
          <Column header="Owner" style="width: 12rem">
            <template #body="{ data }">
              <Select v-model="data.owner" :options="ownerOptions" option-label="label" option-value="value" fluid />
            </template>
          </Column>
          <Column header="Description">
            <template #body="{ data }">
              <InputText v-model="data.description" fluid />
            </template>
          </Column>
          <Column header="Type" style="width: 10rem">
            <template #body="{ data }">
              <Select v-model="data.type" :options="incomeTypeOptions" option-label="label" option-value="value" fluid />
            </template>
          </Column>
          <Column header="Amount" style="width: 12rem">
            <template #body="{ data }">
              <InputNumber v-model="data.amount" mode="currency" currency="USD" :min-fraction-digits="2" fluid />
            </template>
          </Column>
          <Column header="" style="width: 4rem">
            <template #body="{ data }">
              <Button icon="pi pi-trash" severity="danger" outlined rounded aria-label="Delete income" @click="confirmDeleteIncome(data)" />
            </template>
          </Column>
        </DataTable>
      </template>
    </Card>

    <!-- Expense -->
    <Card id="expense-section" class="mb-4">
      <template #title>Expense</template>
      <template #content>
        <DataTable :value="bill.expenses" data-key="id" striped-rows :row-style="expenseRowStyle">
          <template #footer>
            <span class="text-muted-color text-sm">{{ bill.expenses.length }} total &mdash; {{ fmt(bill.expenses.reduce((s, e) => s + (e.amount ?? 0), 0)) }}</span>
          </template>
          <template #empty>
            <div class="empty-state">
              <i class="pi pi-receipt" />
              <div class="empty-state-title">No expense rows</div>
              <div>Use <b>Add Expense</b> in the toolbar to record one. Toggle <b>Has details</b> to attach line items.</div>
            </div>
          </template>
          <Column header="Name">
            <template #body="{ data }">
              <InputText v-model="data.name" fluid />
            </template>
          </Column>
          <Column header="Paid by" style="width: 12rem">
            <template #body="{ data }">
              <Select v-model="data.paid" :options="ownerOptions" option-label="label" option-value="value" fluid />
            </template>
          </Column>
          <Column header="Amount" style="width: 12rem">
            <template #body="{ data }">
              <InputNumber v-model="data.amount" mode="currency" currency="USD" :min-fraction-digits="2" :disabled="data.hasDetails" fluid />
            </template>
          </Column>
          <Column header="Details" style="width: 14rem">
            <template #body="{ data }">
              <div class="flex items-center gap-2">
                <ToggleSwitch :model-value="data.hasDetails" @update:model-value="toggleHasDetails(data, $event)" />
                <Button
                  v-if="data.hasDetails"
                  icon="pi pi-list"
                  severity="secondary"
                  :label="`${(data.details || []).length}`"
                  @click="openDetails(data)"
                />
              </div>
            </template>
          </Column>
          <Column header="" style="width: 4rem">
            <template #body="{ data }">
              <Button icon="pi pi-trash" severity="danger" outlined rounded aria-label="Delete expense" @click="confirmDeleteExpense(data)" />
            </template>
          </Column>
        </DataTable>
      </template>
    </Card>
  </template>

  <DetailsDialog
    v-if="editingExpense"
    v-model:visible="detailsDialogOpen"
    :details="editingExpense.details || []"
    :owners="owners"
    :expense-name="editingExpense.name"
    @update:details="applyDetails"
  />
</template>

<style scoped>
/* Fallback for narrow phones: scroll inside the card instead of overflowing it */
.summary-scroll {
  overflow-x: auto;
}
.summary-grid {
  width: 100%;
  border-collapse: collapse;
  font-variant-numeric: tabular-nums;
}
/* Mirrors a DataTable using its theme tokens. Reads like a receipt: groups and rules carry the structure, so no stripes */
.summary-grid th,
.summary-grid td {
  padding: var(--p-datatable-body-cell-padding);
  text-align: right;
  white-space: nowrap;
  border-bottom: 1px solid var(--p-datatable-body-cell-border-color);
}
.summary-grid thead th {
  background: var(--p-datatable-header-cell-background);
  color: var(--p-datatable-header-cell-color);
  border-bottom-color: var(--p-datatable-header-cell-border-color);
  text-align: left;
  font-weight: var(--p-datatable-column-title-font-weight);
}
.summary-grid thead th:not(:first-child) {
  text-align: right;
}
.summary-grid tbody th {
  text-align: left;
  font-weight: var(--p-typography-font-weight);
  color: var(--p-text-muted-color);
}
.summary-grid .calc-group th {
  color: var(--p-text-color);
  font-weight: var(--p-datatable-column-title-font-weight);
}
.calc-op {
  display: inline-block;
  width: 1.25rem;
}
.summary-grid .calc-subtotal > *,
.summary-grid .calc-balance > * {
  color: var(--p-text-color);
  font-weight: var(--p-datatable-column-title-font-weight);
}
/* Collapsed borders of equal width: the row above wins, so color its bottom edge */
.summary-grid tr:has(+ .calc-subtotal) > * {
  border-bottom-color: var(--p-text-muted-color);
}
.summary-grid .calc-balance > * {
  border-top: 2px solid var(--p-text-muted-color);
}
.summary-bar {
  display: flex;
  height: 6px;
  border-radius: 3px;
  overflow: hidden;
}
.stale-icon {
  color: var(--p-orange-500);
  cursor: default;
}
</style>
