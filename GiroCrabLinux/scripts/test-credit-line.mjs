import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import vm from "node:vm";
import { test } from "node:test";

// Kontokopf (#1143, #2626): "Verfügbar X von Y" of a card (BalanceHeaderView.swift › balanceSummary)
const source = readFileSync(new URL("../qml/StreamHeaderCard.qml", import.meta.url), "utf8");
function bodyAfter(marker) {
    assert.ok(source.includes(marker), marker);
    const start = source.indexOf("{", source.indexOf(marker));
    let depth = 1, end = start + 1;
    for (; depth && end < source.length; end++) {
        if (source[end] === "{") depth++;
        if (source[end] === "}") depth--;
    }
    assert.equal(depth, 0);
    return source.slice(start + 1, end - 1);
}
const ctx = { qsTr: s => s, Fmt: { money: (c, cur) => `${c} ${cur}` } };
vm.createContext(ctx);
vm.runInContext(`String.prototype.arg = function (v) { return this.replace(/%\\d/, v) };
function creditLine(a) {${bodyAfter("function creditLine(a)")}}
function visaUsedCredit(a) {${bodyAfter("function visaUsedCredit(a)")}}`, ctx);
const card = (o = {}) => ({ balance_cents: -12000, currency: "EUR", credit_limit_cents: null, available_credit_cents: null, ...o });

test("without a credit line or an available figure nothing is shown", () => {
    assert.equal(ctx.creditLine(null), "");
    assert.equal(ctx.creditLine(card()), "");
    assert.equal(ctx.creditLine({ balance_cents: 0, currency: "EUR" }), "");
});

test("the available amount is the credit line less what is owed", () => {
    assert.equal(ctx.creditLine(card({ credit_limit_cents: 500000 })), "Verfügbar 488000 EUR von 500000 EUR");
});

test("a debt beyond the credit line leaves nothing available, never a negative amount", () => {
    assert.equal(ctx.creditLine(card({ credit_limit_cents: 10000 })), "Verfügbar 0 EUR von 10000 EUR");
});

test("the bank's own available figure wins, with or without a known credit line", () => {
    assert.equal(ctx.creditLine(card({ credit_limit_cents: 500000, available_credit_cents: 470000 })), "Verfügbar 470000 EUR von 500000 EUR");
    assert.equal(ctx.creditLine(card({ available_credit_cents: 470000 })), "Verfügbar 470000 EUR");
});

test("a reported 0 is a figure, not a missing one", () => {
    assert.equal(ctx.creditLine(card({ credit_limit_cents: 500000, available_credit_cents: 0 })), "Verfügbar 0 EUR von 500000 EUR");
});

test("Amazon Visa shows used credit in the header, with only availability in the second line", () => {
    const visa = {connector: "AmazonVisa", credit_limit_cents: 500000, available_credit_cents: 470000};
    const a = card(visa);
    assert.equal(ctx.visaUsedCredit(a), 30000);
    assert.equal(a.balance_cents, -12000);
    assert.equal(ctx.creditLine(a), "Verfügbar 470000 EUR von 500000 EUR");
    assert.equal(ctx.creditLine(card({...visa, available_credit_cents: null})), "Verfügbar 488000 EUR von 500000 EUR");
    assert.equal(ctx.creditLine(card({...visa, credit_limit_cents: null})), "Verfügbar 470000 EUR");
});

test("used credit requires both reported values and belongs only to Amazon Visa", () => {
    const visa = {connector: "AmazonVisa", credit_limit_cents: 500000, available_credit_cents: 500000};
    assert.equal(ctx.visaUsedCredit(card(visa)), 0);
    assert.equal(ctx.visaUsedCredit(card({...visa, available_credit_cents: null})), null);
    assert.equal(ctx.visaUsedCredit(card({...visa, credit_limit_cents: null})), null);
    assert.equal(ctx.visaUsedCredit(card({...visa, connector: "AmericanExpress"})), null);
    assert.equal(ctx.visaUsedCredit(card({...visa, available_credit_cents: -500})), 500500);
    assert.equal(ctx.visaUsedCredit(card({...visa, credit_limit_cents: Number.MAX_SAFE_INTEGER, available_credit_cents: -1})), null);
});

// Evaluate the real header visibility bindings, without launching Qt or opening a vault.
function headerLayout(a, compact, selectedItem = null) {
    const used = ctx.visaUsedCredit(a);
    const visaBinding = source.match(/readonly property bool usesVisaHeader: ([^\n]+)/)[1];
    const labelBinding = source.match(/Text \{ visible: ([^;]+); Layout\.alignment: Qt\.AlignRight; text: card\.balance \? card\.balance\.label/)[1];
    const lineBinding = source.match(/readonly property string line: ([^\n]+)/)[1];
    const usesVisaHeader = vm.runInNewContext(visaBinding, {
        selectedItem, visaUsed: used, AppModel: { headerBalance: { cents: a.balance_cents } }
    });
    const card = { compact, selectedItem, usesVisaHeader, account: a, creditLine: ctx.creditLine };
    return {
        label: vm.runInNewContext(labelBinding, { card }),
        available: vm.runInNewContext(lineBinding, { card })
    };
}

test("Visa header has only the used amount and availability, even in compact mode", () => {
    const a = card({connector: "AmazonVisa", credit_limit_cents: 500000, available_credit_cents: 470000});
    for (const compact of [false, true]) {
        assert.deepEqual(headerLayout(a, compact), {
            label: false, available: "Verfügbar 470000 EUR von 500000 EUR"
        });
    }
});

test("normal headers keep the balance label and existing compact behavior", () => {
    const a = card({connector: "AmericanExpress", credit_limit_cents: 500000, available_credit_cents: 470000});
    assert.deepEqual(headerLayout(a, false), {label: true, available: "Verfügbar 470000 EUR von 500000 EUR"});
    assert.deepEqual(headerLayout(a, true), {label: false, available: ""});
    const missing = {...a, connector: "AmazonVisa", available_credit_cents: null};
    assert.deepEqual(headerLayout(missing, false), {label: true, available: "Verfügbar 488000 EUR von 500000 EUR"});
});
