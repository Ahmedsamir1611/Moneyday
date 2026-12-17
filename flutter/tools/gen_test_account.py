#!/usr/bin/env python3
"""A test account with enough in it to exercise every screen.

Nothing here is his data: the categories come from the app's own taxonomy, and
every account, entry, budget, bill and goal is generated. It is written in the
same shape as an account document so the review hook can open it.

usage: python3 tools/gen_test_account.py > /downloads/md-test-account.json
"""
import json
import random
import time
from datetime import date, timedelta

random.seed(20261217)

tree = json.load(open('tools/category_tree.json'))
parents = tree['parents']
children = tree['children']

# The categories key is the tree, flattened: each parent, then its children.
cats = []
for p in parents:
    cats.append({'id': p['id'], 'en': p['en'], 'ar': p['ar'], 'ic': p.get('ic', '')})
    for c in children:
        if c.get('g') != p['id']:
            continue
        cats.append({'id': c['id'], 'en': c['en'], 'ar': c['ar'], 'g': p['id'], 'ic': c.get('ic', '')})
# Spending never lands on the income tree: a "Where it went" row called Income
# is a data mistake, not a category.
_income_ids = {c['id'] for c in cats if c['id'] == 'income'}
_income_kids = {c['id'] for c in cats if c.get('g') in _income_ids}
leaf = [c for c in cats if c.get('g') and c['id'] not in _income_kids]
income_leaf = [c for c in cats if c['id'] in _income_kids] or leaf

accounts = [
    {'id': 'a1', 'name': 'Cash', 'opening': 1200.0, 'kind': 'cash', 'cur': 'EGP'},
    {'id': 'a2', 'name': 'Test Bank', 'opening': 8400.0, 'kind': 'bank', 'keys': ['5001', '4368'],
     'cur': 'EGP', 'icon': 'assets/banks/hsbc.png'},
    {'id': 'a3', 'name': 'Second Bank', 'opening': 2100.0, 'kind': 'bank', 'cur': 'EGP',
     'icon': 'assets/banks/qnb.png'},
    {'id': 'a4', 'name': 'Wallet', 'opening': 600.0, 'kind': 'wallet', 'cur': 'EGP'},
    {'id': 'a5', 'name': 'Old Bank', 'opening': 0.0, 'kind': 'bank', 'keys': ['9957'], 'cur': 'EGP',
     'icon': 'assets/banks/cib.png'},
    {'id': 'a6', 'name': 'Credit card', 'opening': -1800.0, 'kind': 'card', 'cur': 'EGP'},
]

start = date(2026, 6, 25)
rows = []
n = 0
day = start
while day <= date(2026, 12, 17):
    for _ in range(random.randint(1, 4)):
        n += 1
        cat = random.choice(leaf)
        acct = random.choice(['a1', 'a2', 'a2', 'a3', 'a4', 'a6'])
        amount = random.choice([1500, 2500, 4500, 7900, 12000, 25000, 45000, 120000])
        desc = random.choice(['', 'Weekly shop', 'Lunch with the team', 'Fuel',
                              'A very long note about what this was for and why it matters',
                              'Pharmacy', 'Cinema'])
        rows.append([n, day.strftime('%Y%m%d'), 0, amount, cat['id'], acct, desc, 0,
                     random.choice(['', 'Talabat', 'Uber', 'Amazon', 'Local shop']),
                     '%02d:%02d' % (random.randint(7, 22), random.randint(0, 59)), ''])
    if day.day % 9 == 0:
        n += 1
        rows.append([n, day.strftime('%Y%m%d'), 1, 1450000, 'salary', 'a2', 'Salary', 0, 'Employer',
                     '09:00', ''])
    if day.day % 11 == 0:
        n += 1
        rows.append([n, day.strftime('%Y%m%d'), 2, 50000, 'other', 'a2', 'Transfer', 'a1', '', '18:30', ''])
    day += timedelta(days=1)

bills = [
    {'id': 'b1', 'name': 'Internet', 'a': 450.0, 'sub': True, 'day': 18, 'paid': [], 'ac': 'a1'},
    {'id': 'b2', 'name': 'Streaming', 'a': 165.0, 'sub': True, 'day': 21, 'paid': [], 'ac': 'a2'},
    {'id': 'b3', 'name': 'Gym', 'a': 700.0, 'sub': False, 'day': 27, 'paid': [], 'ac': 'a1'},
    {'id': 'b4', 'name': 'Rent', 'a': 6000.0, 'sub': False, 'day': 1, 'paid': [], 'ac': 'a1'},
    {'id': 'b5', 'name': 'Phone', 'a': 300.0, 'sub': True, 'day': 5, 'paid': [], 'ac': 'a4'},
]

budgets = {c['id']: float(random.choice([1000, 2000, 3000, 5000])) for c in random.sample(leaf, 8)}
goals = [{'id': 'g1', 'name': 'New laptop', 'saved': 12000.0, 'target': 28000.0}]
settings = {'lang': 'en', 'theme': 'light', 'country': 'EG', 'cur': 'EGP', 'accent': 'indigo',
            'monthStart': 25, 'accIcons': {}}

doc = {
    'rev': 1,
    'ts': int(time.time() * 1000),
    'data': {
        'money-tracker.accounts.v1': json.dumps(accounts, ensure_ascii=False),
        'money-tracker.bills.v1': json.dumps(bills, ensure_ascii=False),
        'money-tracker.budgets.v1': json.dumps(budgets, ensure_ascii=False),
        'money-tracker.categories.v1': json.dumps(cats, ensure_ascii=False),
        'money-tracker.entries.v1': json.dumps(rows, ensure_ascii=False),
        'money-tracker.goals.v1': json.dumps(goals, ensure_ascii=False),
        'money-tracker.settings.v1': json.dumps(settings, ensure_ascii=False),
    },
}
print(json.dumps(doc, ensure_ascii=False))
