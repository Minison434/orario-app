'use strict';
// Tests of firestore.rules on the local Firestore emulator. Run: npm test (in tools/rules-test).
const { describe, it, before, after, beforeEach } = require('node:test');
const { readFileSync } = require('node:fs');
const path = require('node:path');
const {
  initializeTestEnvironment, assertSucceeds, assertFails,
} = require('@firebase/rules-unit-testing');
const { doc, getDoc, setDoc, updateDoc, deleteDoc, getDocs, collection, writeBatch, Timestamp, serverTimestamp } =
  require('firebase/firestore');

let env;
const G = 'g1';
const S1 = '20261012-20261018|milk|volume'; // a list line
const S2 = '20261012-20261018|eggs|count';
const day = 24 * 3600 * 1000;
const inFuture = (ms) => Timestamp.fromMillis(Date.now() + ms);
const inPast = (ms) => Timestamp.fromMillis(Date.now() - ms);

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-orario',
    firestore: { rules: readFileSync(path.join(__dirname, '../../firestore.rules'), 'utf8') },
  });
});
after(async () => { await env.cleanup(); });

// Group with one person per role, plus a stranger and an anonymous user.
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, `groups/${G}`), { ownerId: 'owner', createdAt: Timestamp.now() });
    for (const [uid, role] of [['owner', 'owner'], ['mem', 'member'], ['gst', 'guest'], ['kid', 'child']]) {
      await setDoc(doc(db, `groups/${G}/members/${uid}`), { role });
    }
    await setDoc(doc(db, `groups/${G}/plan/p1`), { date: '2026-10-14', meal: 'dinner', recipe: 'borscht', portions: 2 });
    await setDoc(doc(db, `groups/${G}/budget/main`), { period: 'week', kopecks: 500000 });
    await setDoc(doc(db, `groups/${G}/shopping/${S1}`), { purchased: false });
    await setDoc(doc(db, `groups/${G}/invites/live`), {
      role: 'guest', createdAt: Timestamp.now(), expiresAt: inFuture(day), status: 'pending', invitedBy: 'owner',
    });
    await setDoc(doc(db, `groups/${G}/invites/old`), {
      role: 'guest', createdAt: inPast(9 * day), expiresAt: inPast(2 * day), status: 'pending', invitedBy: 'owner',
    });
    await setDoc(doc(db, `groups/${G}/invites/done`), {
      role: 'guest', createdAt: Timestamp.now(), expiresAt: inFuture(day), status: 'revoked', invitedBy: 'owner',
    });
  });
});

const as = (uid) => env.authenticatedContext(uid).firestore();
const anon = () => env.unauthenticatedContext().firestore();

describe('reading', () => {
  for (const uid of ['owner', 'mem', 'gst', 'kid']) {
    it(`${uid} reads group, members, plan, budget, shopping`, async () => {
      const db = as(uid);
      await assertSucceeds(getDoc(doc(db, `groups/${G}`)));
      await assertSucceeds(getDoc(doc(db, `groups/${G}/members/owner`)));
      await assertSucceeds(getDoc(doc(db, `groups/${G}/plan/p1`)));
      await assertSucceeds(getDoc(doc(db, `groups/${G}/budget/main`)));
      await assertSucceeds(getDoc(doc(db, `groups/${G}/shopping/${S1}`)));
    });
  }
  it('a stranger and an anonymous user read nothing', async () => {
    for (const db of [as('stranger'), anon()]) {
      await assertFails(getDoc(doc(db, `groups/${G}`)));
      await assertFails(getDoc(doc(db, `groups/${G}/members/owner`)));
      await assertFails(getDoc(doc(db, `groups/${G}/plan/p1`)));
      await assertFails(getDoc(doc(db, `groups/${G}/budget/main`)));
      await assertFails(getDoc(doc(db, `groups/${G}/shopping/${S1}`)));
    }
  });
  it('unknown collections are denied for everybody', async () => {
    await assertFails(getDoc(doc(as('owner'), `groups/${G}/secrets/x`)));
    await assertFails(setDoc(doc(as('owner'), `groups/${G}/secrets/x`), { a: 1 }));
    await assertFails(getDoc(doc(as('owner'), 'other/x')));
  });
});

const entry = (extra = {}) => ({ date: '2026-10-15', meal: 'lunch', recipe: 'syrnyky', portions: 3, ...extra });

describe('plan', () => {
  for (const uid of ['owner', 'mem']) {
    it(`${uid} creates, changes and removes dishes`, async () => {
      const db = as(uid);
      await assertSucceeds(setDoc(doc(db, `groups/${G}/plan/p2`), entry()));
      await assertSucceeds(setDoc(doc(db, `groups/${G}/plan/p3`), entry({ batch: 'syrnyky@2026-10-15-lunch' })));
      await assertSucceeds(updateDoc(doc(db, `groups/${G}/plan/p1`), { portions: 3 }));
      await assertSucceeds(deleteDoc(doc(db, `groups/${G}/plan/p1`)));
    });
  }
  for (const uid of ['gst', 'kid', 'stranger']) {
    it(`${uid} can not change the plan`, async () => {
      const db = as(uid);
      await assertFails(setDoc(doc(db, `groups/${G}/plan/p2`), entry()));
      await assertFails(updateDoc(doc(db, `groups/${G}/plan/p1`), { portions: 3 }));
      await assertFails(deleteDoc(doc(db, `groups/${G}/plan/p1`)));
    });
  }
  it('an anonymous user can not write', async () => {
    await assertFails(setDoc(doc(anon(), `groups/${G}/plan/p2`), entry()));
  });
  it('a dish with a wrong shape is refused', async () => {
    const db = as('mem');
    const bad = [
      entry({ portions: 0 }), entry({ portions: 100 }), entry({ portions: 2.5 }), entry({ portions: '2' }),
      entry({ meal: 'brunch' }), entry({ date: '2026-1-5' }), entry({ date: 20261015 }),
      entry({ recipe: '' }), entry({ recipe: 'a/b' }), entry({ recipe: 'x'.repeat(65) }),
      entry({ batch: 'a b' }), entry({ batch: 5 }),
      entry({ extra: 'field' }), entry({ note: 'x'.repeat(5000) }),
    ];
    for (const [i, data] of bad.entries()) {
      await assertFails(setDoc(doc(db, `groups/${G}/plan/bad${i}`), data), `case ${i}`);
    }
    const { recipe, ...noRecipe } = entry();
    await assertFails(setDoc(doc(db, `groups/${G}/plan/nr`), noRecipe));
    await assertFails(updateDoc(doc(db, `groups/${G}/plan/p1`), { portions: 500 }));
    await assertFails(updateDoc(doc(db, `groups/${G}/plan/p1`), { evil: 'yes' }));
  });
  it('the id of a dish must be plain', async () => {
    const db = as('mem');
    for (const id of ['a.b', 'a b', 'x'.repeat(41)]) {
      await assertFails(setDoc(doc(db, `groups/${G}/plan`, id), entry()), id);
    }
    await assertSucceeds(setDoc(doc(db, `groups/${G}/plan`, 'old-1a2b'), entry()));
  });
});

describe('budget', () => {
  for (const uid of ['owner', 'mem']) {
    it(`${uid} sets and removes the budget`, async () => {
      const db = as(uid);
      await assertSucceeds(setDoc(doc(db, `groups/${G}/budget/main`), { period: 'day', kopecks: 30000 }));
      await assertSucceeds(updateDoc(doc(db, `groups/${G}/budget/main`), { kopecks: 40000 }));
      await assertSucceeds(deleteDoc(doc(db, `groups/${G}/budget/main`)));
    });
  }
  for (const uid of ['gst', 'kid', 'stranger']) {
    it(`${uid} can not change the budget`, async () => {
      const db = as(uid);
      await assertFails(setDoc(doc(db, `groups/${G}/budget/main`), { period: 'day', kopecks: 100 }));
      await assertFails(updateDoc(doc(db, `groups/${G}/budget/main`), { kopecks: 1 }));
      await assertFails(deleteDoc(doc(db, `groups/${G}/budget/main`)));
    });
  }
  it('a budget with a wrong shape or id is refused', async () => {
    const db = as('mem');
    const bad = [
      { period: 'year', kopecks: 100 }, { period: 'day', kopecks: 0 }, { period: 'day', kopecks: -5 },
      { period: 'day', kopecks: 1.5 }, { period: 'day', kopecks: '100' }, { period: 'day', kopecks: 1e12 },
      { period: 'day' }, { kopecks: 100 }, { period: 'day', kopecks: 100, extra: 1 },
    ];
    for (const [i, data] of bad.entries()) {
      await assertFails(setDoc(doc(db, `groups/${G}/budget/main`), data), `case ${i}`);
    }
    await assertFails(setDoc(doc(db, `groups/${G}/budget/other`), { period: 'day', kopecks: 100 }));
  });
});

describe('shopping marks', () => {
  for (const uid of ['owner', 'mem', 'kid']) {
    it(`${uid} marks and unmarks a line, also a new one`, async () => {
      const db = as(uid);
      await assertSucceeds(updateDoc(doc(db, `groups/${G}/shopping/${S1}`), { purchased: true }));
      await assertSucceeds(setDoc(doc(db, `groups/${G}/shopping/${S2}`), { purchased: true }));
      await assertSucceeds(setDoc(doc(db, `groups/${G}/shopping/${S2}`), { purchased: false }));
    });
  }
  it('the child can not do anything but flip "purchased"', async () => {
    const db = as('kid');
    await assertFails(setDoc(doc(db, `groups/${G}/shopping/${S2}`), { purchased: true, item: 'candy' }));
    await assertFails(updateDoc(doc(db, `groups/${G}/shopping/${S1}`), { item: 'candy' }));
    await assertFails(setDoc(doc(db, `groups/${G}/shopping/${S2}`), { purchased: 'yes' }));
    await assertFails(setDoc(doc(db, `groups/${G}/shopping/${S2}`), {}));
    await assertFails(deleteDoc(doc(db, `groups/${G}/shopping/${S1}`)));
  });
  it('the owner and the member can remove a stale line', async () => {
    await assertSucceeds(deleteDoc(doc(as('owner'), `groups/${G}/shopping/${S1}`)));
  });
  it('the guest and a stranger can not mark anything', async () => {
    for (const uid of ['gst', 'stranger']) {
      await assertFails(updateDoc(doc(as(uid), `groups/${G}/shopping/${S1}`), { purchased: true }));
      await assertFails(setDoc(doc(as(uid), `groups/${G}/shopping/${S2}`), { purchased: true }));
      await assertFails(deleteDoc(doc(as(uid), `groups/${G}/shopping/${S1}`)));
    }
  });
  it('only a real list line is accepted as an id', async () => {
    const db = as('mem');
    for (const id of ['milk', '20261012-20261018|milk|weight', '2026-10-12|milk|mass',
      '20261012-20261018|milk|mass|x']) {
      await assertFails(setDoc(doc(db, `groups/${G}/shopping`, id), { purchased: true }), id);
    }
    await assertSucceeds(setDoc(doc(db, `groups/${G}/shopping/20261012-20261018|own_p_17|count`), { purchased: true }));
  });
});

describe('creating a group', () => {
  it('the creator becomes the owner (group and owner member in one batch)', async () => {
    const db = as('alice');
    const b = writeBatch(db);
    b.set(doc(db, 'groups/new'), { ownerId: 'alice', createdAt: serverTimestamp() });
    b.set(doc(db, 'groups/new/members/alice'), { role: 'owner' });
    await assertSucceeds(b.commit());
  });
  it('can not create a group for another owner', async () => {
    const db = as('alice');
    await assertFails(setDoc(doc(db, 'groups/new'), { ownerId: 'bob', createdAt: serverTimestamp() }));
  });
  it('anonymous users can not create groups', async () => {
    await assertFails(setDoc(doc(anon(), 'groups/new'), { ownerId: 'x', createdAt: serverTimestamp() }));
  });
  it('can not make yourself owner of an existing group', async () => {
    await assertFails(setDoc(doc(as('stranger'), `groups/${G}/members/stranger`), { role: 'owner' }));
  });
  it('a group can not be changed after it was created', async () => {
    await assertFails(updateDoc(doc(as('owner'), `groups/${G}`), { ownerId: 'mem' }));
  });
});

describe('invitations', () => {
  const invite = (extra = {}) => ({
    role: 'child', createdAt: serverTimestamp(), expiresAt: inFuture(7 * day), status: 'pending', invitedBy: 'owner', ...extra,
  });

  it('only the owner creates invitations', async () => {
    await assertSucceeds(setDoc(doc(as('owner'), `groups/${G}/invites/n1`), invite()));
    for (const uid of ['mem', 'gst', 'kid', 'stranger']) {
      await assertFails(setDoc(doc(as(uid), `groups/${G}/invites/n2`), invite({ invitedBy: uid })), uid);
    }
  });
  it('an invitation can not give the owner role, must be pending, short and well formed', async () => {
    const db = as('owner');
    await assertFails(setDoc(doc(db, `groups/${G}/invites/n`), invite({ role: 'owner' })));
    await assertFails(setDoc(doc(db, `groups/${G}/invites/n`), invite({ status: 'accepted' })));
    await assertFails(setDoc(doc(db, `groups/${G}/invites/n`), invite({ expiresAt: inPast(day) })));
    await assertFails(setDoc(doc(db, `groups/${G}/invites/n`), invite({ expiresAt: inFuture(40 * day) })));
    await assertFails(setDoc(doc(db, `groups/${G}/invites/n`), invite({ invitedBy: 'mem' })));
    await assertFails(setDoc(doc(db, `groups/${G}/invites/n`), invite({ extra: 1 })));
  });
  it('anyone signed in can read an invitation by its id, but only the owner lists them', async () => {
    await assertSucceeds(getDoc(doc(as('stranger'), `groups/${G}/invites/live`)));
    await assertFails(getDoc(doc(anon(), `groups/${G}/invites/live`)));
    await assertSucceeds(getDocs(collection(as('owner'), `groups/${G}/invites`)));
    await assertFails(getDocs(collection(as('stranger'), `groups/${G}/invites`)));
    await assertFails(getDocs(collection(as('mem'), `groups/${G}/invites`)));
  });

  it('a stranger joins: invitation accepted and member created in one batch', async () => {
    const db = as('newbie');
    const b = writeBatch(db);
    b.update(doc(db, `groups/${G}/invites/live`), { status: 'accepted', acceptedBy: 'newbie' });
    b.set(doc(db, `groups/${G}/members/newbie`), { role: 'guest', inviteId: 'live' });
    await assertSucceeds(b.commit());
  });
  it('joining with another role than the invitation gives is denied', async () => {
    const db = as('newbie');
    const b = writeBatch(db);
    b.update(doc(db, `groups/${G}/invites/live`), { status: 'accepted', acceptedBy: 'newbie' });
    b.set(doc(db, `groups/${G}/members/newbie`), { role: 'member', inviteId: 'live' });
    await assertFails(b.commit());
  });
  it('joining without accepting the invitation is denied', async () => {
    await assertFails(setDoc(doc(as('newbie'), `groups/${G}/members/newbie`), { role: 'guest', inviteId: 'live' }));
  });
  it('joining for somebody else is denied', async () => {
    const db = as('newbie');
    const b = writeBatch(db);
    b.update(doc(db, `groups/${G}/invites/live`), { status: 'accepted', acceptedBy: 'newbie' });
    b.set(doc(db, `groups/${G}/members/friend`), { role: 'guest', inviteId: 'live' });
    await assertFails(b.commit());
  });
  it('accepting in the name of somebody else is denied', async () => {
    const db = as('newbie');
    const b = writeBatch(db);
    b.update(doc(db, `groups/${G}/invites/live`), { status: 'accepted', acceptedBy: 'friend' });
    b.set(doc(db, `groups/${G}/members/newbie`), { role: 'guest', inviteId: 'live' });
    await assertFails(b.commit());
  });
  it('an expired invitation can not be accepted', async () => {
    const db = as('newbie');
    const b = writeBatch(db);
    b.update(doc(db, `groups/${G}/invites/old`), { status: 'accepted', acceptedBy: 'newbie' });
    b.set(doc(db, `groups/${G}/members/newbie`), { role: 'guest', inviteId: 'old' });
    await assertFails(b.commit());
    await assertFails(updateDoc(doc(db, `groups/${G}/invites/old`), { status: 'accepted', acceptedBy: 'newbie' }));
  });
  it('a revoked invitation can not be accepted', async () => {
    const db = as('newbie');
    const b = writeBatch(db);
    b.update(doc(db, `groups/${G}/invites/done`), { status: 'accepted', acceptedBy: 'newbie' });
    b.set(doc(db, `groups/${G}/members/newbie`), { role: 'guest', inviteId: 'done' });
    await assertFails(b.commit());
  });
  it('an invitation can be used only once', async () => {
    const first = as('newbie');
    const b = writeBatch(first);
    b.update(doc(first, `groups/${G}/invites/live`), { status: 'accepted', acceptedBy: 'newbie' });
    b.set(doc(first, `groups/${G}/members/newbie`), { role: 'guest', inviteId: 'live' });
    await assertSucceeds(b.commit());
    const second = as('latecomer');
    const b2 = writeBatch(second);
    b2.update(doc(second, `groups/${G}/invites/live`), { status: 'accepted', acceptedBy: 'latecomer' });
    b2.set(doc(second, `groups/${G}/members/latecomer`), { role: 'guest', inviteId: 'live' });
    await assertFails(b2.commit());
  });
  it('a member can not take a new role through an invitation (the member document exists)', async () => {
    const db = as('gst');
    const b = writeBatch(db);
    b.update(doc(db, `groups/${G}/invites/live`), { status: 'accepted', acceptedBy: 'gst' });
    b.set(doc(db, `groups/${G}/members/gst`), { role: 'guest', inviteId: 'live' });
    // Rewriting an own member document is an update, which is owner-only.
    await assertFails(b.commit());
  });
  it('the invited person can decline; the owner can revoke; others can not revoke', async () => {
    await assertSucceeds(updateDoc(doc(as('newbie'), `groups/${G}/invites/live`), { status: 'declined' }));
  });
  it('revoking: only the owner', async () => {
    await assertFails(updateDoc(doc(as('mem'), `groups/${G}/invites/live`), { status: 'revoked' }));
    await assertFails(updateDoc(doc(as('stranger'), `groups/${G}/invites/live`), { status: 'revoked' }));
    await assertSucceeds(updateDoc(doc(as('owner'), `groups/${G}/invites/live`), { status: 'revoked' }));
  });
  it('an invitation can not be changed in other ways (role, expiry)', async () => {
    await assertFails(updateDoc(doc(as('owner'), `groups/${G}/invites/live`), { role: 'member' }));
    await assertFails(updateDoc(doc(as('owner'), `groups/${G}/invites/live`), { expiresAt: inFuture(20 * day) }));
  });
  it('only the owner deletes invitations', async () => {
    await assertFails(deleteDoc(doc(as('mem'), `groups/${G}/invites/live`)));
    await assertSucceeds(deleteDoc(doc(as('owner'), `groups/${G}/invites/live`)));
  });
});

describe('members', () => {
  it('the owner changes a role of a non-owner', async () => {
    await assertSucceeds(updateDoc(doc(as('owner'), `groups/${G}/members/gst`), { role: 'member' }));
    await assertSucceeds(updateDoc(doc(as('owner'), `groups/${G}/members/kid`), { role: 'guest' }));
  });
  it('nobody else changes roles, not even for themselves', async () => {
    for (const uid of ['mem', 'gst', 'kid', 'stranger']) {
      await assertFails(updateDoc(doc(as(uid), `groups/${G}/members/${uid}`), { role: 'owner' }), uid);
      await assertFails(updateDoc(doc(as(uid), `groups/${G}/members/gst`), { role: 'member' }), uid);
    }
  });
  it('the owner role can not be given, taken or changed', async () => {
    await assertFails(updateDoc(doc(as('owner'), `groups/${G}/members/mem`), { role: 'owner' }));
    await assertFails(updateDoc(doc(as('owner'), `groups/${G}/members/owner`), { role: 'member' }));
  });
  it('a role change touches only the role field', async () => {
    await assertFails(updateDoc(doc(as('owner'), `groups/${G}/members/gst`), { role: 'member', extra: 1 }));
  });
  it('the owner removes any non-owner', async () => {
    for (const uid of ['mem', 'gst', 'kid']) {
      await assertSucceeds(deleteDoc(doc(as('owner'), `groups/${G}/members/${uid}`)), uid);
    }
  });
  it('others can not remove other people', async () => {
    await assertFails(deleteDoc(doc(as('mem'), `groups/${G}/members/gst`)));
    await assertFails(deleteDoc(doc(as('gst'), `groups/${G}/members/mem`)));
    await assertFails(deleteDoc(doc(as('kid'), `groups/${G}/members/mem`)));
    await assertFails(deleteDoc(doc(as('stranger'), `groups/${G}/members/mem`)));
  });
  it('member, guest and child can leave', async () => {
    for (const uid of ['mem', 'gst', 'kid']) {
      await assertSucceeds(deleteDoc(doc(as(uid), `groups/${G}/members/${uid}`)), uid);
    }
  });
  it('the owner can not leave or be removed alone', async () => {
    await assertFails(deleteDoc(doc(as('owner'), `groups/${G}/members/owner`)));
    await assertFails(deleteDoc(doc(as('mem'), `groups/${G}/members/owner`)));
  });
  it('after leaving, access is gone', async () => {
    await deleteDoc(doc(as('kid'), `groups/${G}/members/kid`));
    await assertFails(getDoc(doc(as('kid'), `groups/${G}/plan/p1`)));
  });
});

describe('deleting a group', () => {
  it('only the owner deletes the group', async () => {
    for (const uid of ['mem', 'gst', 'kid', 'stranger']) {
      await assertFails(deleteDoc(doc(as(uid), `groups/${G}`)), uid);
    }
    await assertSucceeds(deleteDoc(doc(as('owner'), `groups/${G}`)));
  });
  it('the owner member document goes away together with the group', async () => {
    const db = as('owner');
    const b = writeBatch(db);
    b.delete(doc(db, `groups/${G}/members/owner`));
    b.delete(doc(db, `groups/${G}`));
    await assertSucceeds(b.commit());
  });
});

describe('the group pointer users/{uid}', () => {
  it('a member writes and reads their own pointer', async () => {
    const db = as('kid');
    await assertSucceeds(setDoc(doc(db, 'users/kid'), { groupId: G }));
    await assertSucceeds(getDoc(doc(db, 'users/kid')));
  });
  it('nobody reads or writes the pointer of another person', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'users/kid'), { groupId: G });
    });
    await assertFails(getDoc(doc(as('owner'), 'users/kid')));
    await assertFails(setDoc(doc(as('owner'), 'users/kid'), { groupId: G }));
    await assertFails(deleteDoc(doc(as('owner'), 'users/kid')));
    await assertFails(getDoc(doc(anon(), 'users/kid')));
  });
  it('the pointer can not point to a group the person is not in', async () => {
    await assertFails(setDoc(doc(as('stranger'), 'users/stranger'), { groupId: G }));
    await assertFails(setDoc(doc(as('kid'), 'users/kid'), { groupId: 'otherGroup' }));
  });
  it('only the groupId field, as a plain id, is accepted', async () => {
    const db = as('kid');
    await assertFails(setDoc(doc(db, 'users/kid'), { groupId: G, role: 'owner' }));
    await assertFails(setDoc(doc(db, 'users/kid'), { groupId: 123 }));
    await assertFails(setDoc(doc(db, 'users/kid'), { groupId: 'g1/../x' }));
    await assertFails(setDoc(doc(db, 'users/kid'), {}));
  });
  it('the pointer can be written in the same batch that creates the membership', async () => {
    const db = as('newbie');
    const b = writeBatch(db);
    b.update(doc(db, `groups/${G}/invites/live`), { status: 'accepted', acceptedBy: 'newbie' });
    b.set(doc(db, `groups/${G}/members/newbie`), { role: 'guest', inviteId: 'live' });
    b.set(doc(db, 'users/newbie'), { groupId: G });
    await assertSucceeds(b.commit());
  });
  it('a person removes their own pointer, also after losing access', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'users/ghost'), { groupId: G });
    });
    await assertSucceeds(deleteDoc(doc(as('ghost'), 'users/ghost')));
  });
  it('the pointer does not give access to the group', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'users/stranger'), { groupId: G });
    });
    await assertFails(getDoc(doc(as('stranger'), `groups/${G}`)));
  });
});

describe('member display name', () => {
  const me = (uid) => doc(as(uid), `groups/${G}/members/${uid}`);
  for (const uid of ['owner', 'mem', 'gst', 'kid']) {
    it(`${uid} sets, changes and clears their own name`, async () => {
      await assertSucceeds(updateDoc(me(uid), { name: 'Оксана' }));
      await assertSucceeds(updateDoc(me(uid), { name: 'Ок' }));
      const { deleteField } = require('firebase/firestore');
      await assertSucceeds(updateDoc(me(uid), { name: deleteField() }));
    });
  }
  it('an empty or too long name or a wrong type is refused', async () => {
    await assertFails(updateDoc(me('kid'), { name: '' }));
    await assertFails(updateDoc(me('kid'), { name: 'a'.repeat(31) }));
    await assertFails(updateDoc(me('kid'), { name: 42 }));
    await assertSucceeds(updateDoc(me('kid'), { name: 'a'.repeat(30) }));
  });
  it('nobody changes the role through the name rule', async () => {
    await assertFails(updateDoc(me('kid'), { name: 'Х', role: 'owner' }));
    await assertFails(updateDoc(me('kid'), { role: 'member' }));
  });
  it('nobody sets the name of another person, not even the owner', async () => {
    await assertFails(updateDoc(doc(as('mem'), `groups/${G}/members/kid`), { name: 'Х' }));
    await assertFails(updateDoc(doc(as('owner'), `groups/${G}/members/kid`), { name: 'Х' }));
  });
  it('a stranger and an anonymous user can not set a name', async () => {
    await assertFails(updateDoc(doc(as('stranger'), `groups/${G}/members/kid`), { name: 'Х' }));
    await assertFails(updateDoc(doc(anon(), `groups/${G}/members/kid`), { name: 'Х' }));
  });
  it('the owner still changes a role', async () => {
    await assertSucceeds(updateDoc(doc(as('owner'), `groups/${G}/members/kid`), { role: 'guest' }));
  });
});
