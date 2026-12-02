// Firestore security rules tests. Run: cd rules_test && npm i && npm test
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import firebase from 'firebase/compat/app';
import 'firebase/compat/firestore';
import { readFileSync } from 'node:fs';
import { before, after, beforeEach, describe, it } from 'node:test';

const TS = () => firebase.firestore.FieldValue.serverTimestamp();
let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-warehouse',
    firestore: { rules: readFileSync('../firestore.rules', 'utf8'), host: '127.0.0.1', port: 8181 },
  });
});
after(async () => env.cleanup());

const user = (o) => ({ name: 'x', trades: [], canAdd: false, canRemove: false, active: true, createdAt: new Date(), ...o });

async function seed() {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (c) => {
    const db = c.firestore();
    await db.doc('config/app').set({ adminCreated: true });
    await db.doc('users/admin').set(user({ role: 'admin', username: 'admin', canAdd: true, canRemove: true }));
    await db.doc('users/t1').set(user({ role: 'technician', username: 't1', trades: ['electrical'], canRemove: true }));
    await db.doc('users/t2').set(user({ role: 'technician', username: 't2', trades: ['plumbing'], canAdd: true }));
    await db.doc('users/t3').set(user({ role: 'technician', username: 't3', trades: ['electrical'], canRemove: true, canAdd: true, active: false }));
    const item = (o) => ({ name: 'كابل', trade: 'electrical', unit: 'متر', qty: 10, minQty: 3, location: 'رف 1', images: [], active: true, ...o });
    await db.doc('items/i1').set(item({}));
    await db.doc('items/i2').set(item({ name: 'ماسورة', trade: 'plumbing', qty: 5 }));
    await db.doc('items/i3').set(item({ name: 'محذوف', active: false }));
    await db.doc('items/i1/images/img1').set({ data: 'AAAA' });
    await db.doc('items/i2/images/img2').set({ data: 'BBBB' });
    await db.doc('movements/m1').set({ itemId: 'i1', itemName: 'كابل', trade: 'electrical', type: 'in', qty: 10, before: 0, after: 10, project: '', note: '', byUid: 'admin', byName: 'x', ts: new Date() });
    await db.doc('movements/m2').set({ itemId: 'i2', itemName: 'ماسورة', trade: 'plumbing', type: 'in', qty: 5, before: 0, after: 5, project: '', note: '', byUid: 'admin', byName: 'x', ts: new Date() });
  });
}
const as = (uid) => env.authenticatedContext(uid).firestore();
const anon = () => env.unauthenticatedContext().firestore();

// Stock change = item update + new movement in ONE batch.
async function stock(db, { uid, itemId = 'i1', itemName = 'كابل', trade = 'electrical', type, qty, before, after, project = 'مشروع أ', note = '', mid = 'mNew', ts = TS(), byUid, itemPatch = {} }) {
  const b = db.batch();
  b.update(db.doc(`items/${itemId}`), { qty: after, lastMovementId: mid, updatedAt: TS(), ...itemPatch });
  b.set(db.doc(`movements/${mid}`), { itemId, itemName, trade, type, qty, before, after, project, note, byUid: byUid ?? uid, byName: 'x', ts });
  return b.commit();
}

describe('config / usernames', () => {
  beforeEach(seed);
  it('anyone can read config/app (login decides setup screen)', () => assertSucceeds(anon().doc('config/app').get()));
  it('config/app cannot be changed', () => assertFails(as('admin').doc('config/app').update({ adminCreated: false })));
  it('config/app cannot be deleted', () => assertFails(as('admin').doc('config/app').delete()));
  it('username lookup works before login', () => assertSucceeds(anon().doc('usernames/t1').get()));
  it('usernames cannot be listed', () => assertFails(anon().collection('usernames').get()));
  it('technician cannot create usernames', () => assertFails(as('t1').doc('usernames/x').set({ uid: 't1', authEmail: 'x@company.local' })));
  it('admin can create usernames', () => assertSucceeds(as('admin').doc('usernames/x').set({ uid: 'u9', authEmail: 'x@company.local' })));
});

describe('first admin bootstrap', () => {
  beforeEach(async () => { await env.clearFirestore(); });
  it('first signed-in user can create admin profile + marker + username in one batch', async () => {
    const db = as('first');
    const b = db.batch();
    b.set(db.doc('users/first'), user({ role: 'admin', username: 'boss', canAdd: true, canRemove: true }));
    b.set(db.doc('usernames/boss'), { uid: 'first', authEmail: 'boss@company.local' });
    b.set(db.doc('config/app'), { adminCreated: true });
    await assertSucceeds(b.commit());
  });
  it('technician role cannot be self-created at setup', async () => {
    const db = as('first');
    const b = db.batch();
    b.set(db.doc('users/first'), user({ role: 'technician', username: 'x' }));
    b.set(db.doc('config/app'), { adminCreated: true });
    await assertFails(b.commit());
  });
  it('marker alone (without admin profile) is denied', () => assertFails(as('first').doc('config/app').set({ adminCreated: true })));
  it('unauthenticated cannot bootstrap', () => assertFails(anon().doc('users/first').set(user({ role: 'admin', username: 'x' }))));
  it('after setup nobody can self-create an admin', async () => {
    await seed();
    await assertFails(as('late').doc('users/late').set(user({ role: 'admin', username: 'late' })));
  });
});

describe('users', () => {
  beforeEach(seed);
  it('technician reads own profile', () => assertSucceeds(as('t1').doc('users/t1').get()));
  it('technician cannot read another profile', () => assertFails(as('t1').doc('users/t2').get()));
  it('technician cannot list users', () => assertFails(as('t1').collection('users').get()));
  it('admin lists users', () => assertSucceeds(as('admin').collection('users').get()));
  it('technician cannot promote himself', () => assertFails(as('t1').doc('users/t1').update({ role: 'admin' })));
  it('technician cannot grant himself permissions', () => assertFails(as('t1').doc('users/t1').update({ canAdd: true })));
  it('admin creates a technician', () => assertSucceeds(as('admin').doc('users/new').set(user({ role: 'technician', username: 'new', trades: ['hvac'] }))));
  it('admin cannot create a second admin', () => assertFails(as('admin').doc('users/new').set(user({ role: 'admin', username: 'new' }))));
  it('admin edits permissions of a technician', () => assertSucceeds(as('admin').doc('users/t1').update({ canAdd: true, trades: ['electrical', 'hvac'] })));
  it('admin disables a technician', () => assertSucceeds(as('admin').doc('users/t1').update({ active: false })));
  it('admin deletes a technician', () => assertSucceeds(as('admin').doc('users/t1').delete()));
  it('admin cannot lock himself out (update self)', () => assertFails(as('admin').doc('users/admin').update({ active: false })));
  it('admin cannot delete himself', () => assertFails(as('admin').doc('users/admin').delete()));
  it('unauthenticated cannot read users', () => assertFails(anon().doc('users/t1').get()));
});

describe('items: reads', () => {
  beforeEach(seed);
  it('technician reads item of his trade', () => assertSucceeds(as('t1').doc('items/i1').get()));
  it('technician cannot read item of another trade', () => assertFails(as('t1').doc('items/i2').get()));
  it('technician cannot read a soft-deleted item', () => assertFails(as('t1').doc('items/i3').get()));
  it('technician list limited to his trade works', () => assertSucceeds(as('t1').collection('items').where('active', '==', true).where('trade', 'in', ['electrical']).get()));
  it('technician list of everything is denied', () => assertFails(as('t1').collection('items').get()));
  it('technician cannot query another trade', () => assertFails(as('t1').collection('items').where('active', '==', true).where('trade', 'in', ['plumbing']).get()));
  it('disabled technician reads nothing', () => assertFails(as('t3').doc('items/i1').get()));
  it('admin reads all items', () => assertSucceeds(as('admin').collection('items').get()));
  it('unauthenticated reads nothing', () => assertFails(anon().doc('items/i1').get()));
});

describe('items: admin writes', () => {
  beforeEach(seed);
  const base = { name: 'جديد', trade: 'tiling', unit: 'علبة', qty: 0, minQty: 2, location: '', images: [], active: true };
  it('admin creates an item with qty 0', () => assertSucceeds(as('admin').doc('items/n1').set(base)));
  it('admin creates an item with opening balance + movement', async () => {
    const db = as('admin'); const b = db.batch();
    b.set(db.doc('items/n1'), { ...base, qty: 7, lastMovementId: 'mo' });
    b.set(db.doc('movements/mo'), { itemId: 'n1', itemName: 'جديد', trade: 'tiling', type: 'in', qty: 7, before: 0, after: 7, project: '', note: 'رصيد افتتاحي', byUid: 'admin', byName: 'x', ts: TS() });
    await assertSucceeds(b.commit());
  });
  it('item with qty > 0 but no movement is denied', () => assertFails(as('admin').doc('items/n1').set({ ...base, qty: 7, lastMovementId: 'ghost' })));
  it('invalid trade is denied', () => assertFails(as('admin').doc('items/n1').set({ ...base, trade: 'magic' })));
  it('negative qty is denied', () => assertFails(as('admin').doc('items/n1').set({ ...base, qty: -1 })));
  it('fractional qty is denied', () => assertFails(as('admin').doc('items/n1').set({ ...base, qty: 1.5 })));
  it('more than 4 images is denied', () => assertFails(as('admin').doc('items/n1').set({ ...base, images: ['a', 'b', 'c', 'd', 'e'] })));
  it('empty name is denied', () => assertFails(as('admin').doc('items/n1').set({ ...base, name: '' })));
  it('admin edits metadata without touching qty', () => assertSucceeds(as('admin').doc('items/i1').update({ minQty: 4, location: 'رف 9' })));
  it('admin cannot change qty without a movement', () => assertFails(as('admin').doc('items/i1').update({ qty: 99 })));
  it('admin soft-deletes (active=false)', () => assertSucceeds(as('admin').doc('items/i1').update({ active: false })));
  it('hard delete is denied even for admin', () => assertFails(as('admin').doc('items/i1').delete()));
  it('technician cannot create items', () => assertFails(as('t1').doc('items/n1').set({ ...base, trade: 'electrical' })));
  it('technician cannot rename items', () => assertFails(as('t1').doc('items/i1').update({ name: 'هاك' })));
  it('technician cannot soft-delete items', () => assertFails(as('t1').doc('items/i1').update({ active: false })));
});

describe('stock movements', () => {
  beforeEach(seed);
  it('technician with canRemove withdraws from his trade', () => assertSucceeds(stock(as('t1'), { uid: 't1', type: 'out', qty: 3, before: 10, after: 7 })));
  it('withdrawing the exact remaining stock is allowed', () => assertSucceeds(stock(as('t1'), { uid: 't1', type: 'out', qty: 10, before: 10, after: 0 })));
  it('withdrawing more than available is denied', () => assertFails(stock(as('t1'), { uid: 't1', type: 'out', qty: 11, before: 10, after: -1 })));
  it('technician without canAdd cannot add', () => assertFails(stock(as('t1'), { uid: 't1', type: 'in', qty: 5, before: 10, after: 15 })));
  it('technician with canAdd adds', () => assertSucceeds(stock(as('t2'), { uid: 't2', itemId: 'i2', itemName: 'ماسورة', trade: 'plumbing', type: 'in', qty: 5, before: 5, after: 10 })));
  it('technician without canRemove cannot withdraw', () => assertFails(stock(as('t2'), { uid: 't2', itemId: 'i2', itemName: 'ماسورة', trade: 'plumbing', type: 'out', qty: 1, before: 5, after: 4 })));
  it('technician cannot touch another trade', () => assertFails(stock(as('t1'), { uid: 't1', itemId: 'i2', itemName: 'ماسورة', trade: 'plumbing', type: 'out', qty: 1, before: 5, after: 4 })));
  it('technician cannot adjust', () => assertFails(stock(as('t1'), { uid: 't1', type: 'adjust', qty: 2, before: 10, after: 8 })));
  it('disabled technician cannot move stock', () => assertFails(stock(as('t3'), { uid: 't3', type: 'out', qty: 1, before: 10, after: 9 })));
  it('wrong math is denied', () => assertFails(stock(as('t1'), { uid: 't1', type: 'out', qty: 3, before: 10, after: 8 })));
  it('stale "before" is denied (concurrent change)', () => assertFails(stock(as('t1'), { uid: 't1', type: 'out', qty: 3, before: 12, after: 9 })));
  it('zero quantity is denied', () => assertFails(stock(as('t1'), { uid: 't1', type: 'out', qty: 0, before: 10, after: 10 })));
  it('fractional quantity is denied', () => assertFails(stock(as('t1'), { uid: 't1', type: 'out', qty: 1.5, before: 10, after: 8.5 })));
  it('withdrawal without a project is denied', () => assertFails(stock(as('t1'), { uid: 't1', type: 'out', qty: 1, before: 10, after: 9, project: '' })));
  it('cannot write a movement as someone else', () => assertFails(stock(as('t1'), { uid: 't1', type: 'out', qty: 1, before: 10, after: 9, byUid: 'admin' })));
  it('client-side fake timestamp is denied', () => assertFails(stock(as('t1'), { uid: 't1', type: 'out', qty: 1, before: 10, after: 9, ts: new Date('2020-01-01') })));
  it('technician cannot change qty without a movement', () => assertFails(as('t1').doc('items/i1').update({ qty: 0 })));
  it('technician cannot touch other fields along with a movement', () => assertFails(stock(as('t1'), { uid: 't1', type: 'out', qty: 1, before: 10, after: 9, itemPatch: { minQty: 0 } })));
  it('movement alone, without the item update, is denied', async () => {
    const db = as('t1');
    await assertFails(db.doc('movements/lonely').set({ itemId: 'i1', itemName: 'كابل', trade: 'electrical', type: 'out', qty: 1, before: 10, after: 9, project: 'p', note: '', byUid: 't1', byName: 'x', ts: TS() }));
  });
  it('admin withdraws and adds', async () => {
    await assertSucceeds(stock(as('admin'), { uid: 'admin', type: 'out', qty: 2, before: 10, after: 8 }));
  });
  it('admin adjusts (تسوية)', () => assertSucceeds(stock(as('admin'), { uid: 'admin', type: 'adjust', qty: 4, before: 10, after: 6, project: '' })));
  it('admin adjust with wrong delta is denied', () => assertFails(stock(as('admin'), { uid: 'admin', type: 'adjust', qty: 4, before: 10, after: 7, project: '' })));
});

describe('movements: immutable ledger + read scope', () => {
  beforeEach(seed);
  it('movements cannot be edited (admin)', () => assertFails(as('admin').doc('movements/m1').update({ qty: 99 })));
  it('movements cannot be deleted (admin)', () => assertFails(as('admin').doc('movements/m1').delete()));
  it('technician cannot edit movements', () => assertFails(as('t1').doc('movements/m1').update({ qty: 1 })));
  it('technician reads movements of his trade', () => assertSucceeds(as('t1').doc('movements/m1').get()));
  it('technician cannot read movements of another trade', () => assertFails(as('t1').doc('movements/m2').get()));
  it('technician movement query by his trade works', () => assertSucceeds(as('t1').collection('movements').where('trade', 'in', ['electrical']).get()));
  it('technician unscoped movement query is denied', () => assertFails(as('t1').collection('movements').get()));
  it('admin reads all movements', () => assertSucceeds(as('admin').collection('movements').get()));
  it('unauthenticated reads nothing', () => assertFails(anon().collection('movements').get()));
});

describe('item images', () => {
  beforeEach(seed);
  it('admin writes an image', () => assertSucceeds(as('admin').doc('items/i1/images/new').set({ data: 'CCCC' })));
  it('oversized image is denied', () => assertFails(as('admin').doc('items/i1/images/big').set({ data: 'x'.repeat(600001) })));
  it('technician reads images of his trade', () => assertSucceeds(as('t1').doc('items/i1/images/img1').get()));
  it('technician cannot read images of another trade', () => assertFails(as('t1').doc('items/i2/images/img2').get()));
  it('technician cannot write images', () => assertFails(as('t1').doc('items/i1/images/x').set({ data: 'D' })));
  it('admin deletes an image', () => assertSucceeds(as('admin').doc('items/i1/images/img1').delete()));
});

describe('default deny', () => {
  beforeEach(seed);
  it('unknown collections are denied', () => assertFails(as('admin').doc('secrets/x').set({ a: 1 })));
});
