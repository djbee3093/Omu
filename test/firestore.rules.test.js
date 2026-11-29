import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, test } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
} from 'firebase/firestore';

let testEnvironment;

before(async () => {
  testEnvironment = await initializeTestEnvironment({
    projectId: 'demo-omu-rules',
    firestore: {
      rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'),
    },
  });
});

after(async () => {
  await testEnvironment.cleanup();
});

beforeEach(async () => {
  await testEnvironment.clearFirestore();
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    const firestore = context.firestore();
    await setDoc(doc(firestore, 'members/alex'), { displayName: 'Alex' });
    await setDoc(doc(firestore, 'members/sam'), { displayName: 'Sam' });
    await setDoc(doc(firestore, 'dinners/2026-09-05'), {
      cookUserId: 'alex',
      dinnerName: 'Pasta',
    });
    await setDoc(doc(firestore, 'suggestions/leftovers'), {
      text: 'Use leftover vegetables',
      createdAt: Timestamp.fromDate(new Date('2026-09-05T00:00:00Z')),
    });
  });
});

test('anonymous users cannot read members or dinners', async () => {
  const firestore = testEnvironment.unauthenticatedContext().firestore();

  await assertFails(getDoc(doc(firestore, 'members/alex')));
  await assertFails(getDocs(collection(firestore, 'members')));
  await assertFails(getDoc(doc(firestore, 'dinners/2026-09-05')));
  await assertFails(getDocs(collection(firestore, 'dinners')));
  await assertFails(getDoc(doc(firestore, 'suggestions/leftovers')));
  await assertFails(getDocs(collection(firestore, 'suggestions')));
  await assertFails(deleteDoc(doc(firestore, 'dinners/2026-09-05')));
  await assertFails(deleteDoc(doc(firestore, 'suggestions/leftovers')));
});

test('unapproved users can check their own approval but not access shared data', async () => {
  const firestore = testEnvironment
    .authenticatedContext('pending-user')
    .firestore();

  const ownMember = await assertSucceeds(
    getDoc(doc(firestore, 'members/pending-user')),
  );
  assert.equal(ownMember.exists(), false);
  await assertFails(getDocs(collection(firestore, 'members')));
  await assertFails(getDocs(collection(firestore, 'dinners')));
  await assertFails(getDocs(collection(firestore, 'suggestions')));
  await assertFails(deleteDoc(doc(firestore, 'dinners/2026-09-05')));
  await assertFails(deleteDoc(doc(firestore, 'suggestions/leftovers')));
  await assertFails(
    setDoc(doc(firestore, 'suggestions/pending'), {
      text: 'Try a new recipe',
      createdAt: serverTimestamp(),
    }),
  );
  await assertFails(
    setDoc(doc(firestore, 'dinners/2026-09-06'), {
      cookUserId: 'alex',
      dinnerName: null,
    }),
  );
});

test('approved members can read the roster and shared dinners', async () => {
  const firestore = testEnvironment.authenticatedContext('alex').firestore();

  const member = await assertSucceeds(getDoc(doc(firestore, 'members/sam')));
  const members = await assertSucceeds(getDocs(collection(firestore, 'members')));
  const dinner = await assertSucceeds(
    getDoc(doc(firestore, 'dinners/2026-09-05')),
  );
  const dinners = await assertSucceeds(getDocs(collection(firestore, 'dinners')));

  assert.equal(member.data().displayName, 'Sam');
  assert.equal(members.size, 2);
  assert.equal(dinner.data().cookUserId, 'alex');
  assert.equal(dinners.size, 1);
});

test('approved members can create and update valid dinner documents', async () => {
  const firestore = testEnvironment.authenticatedContext('alex').firestore();
  const dinner = doc(firestore, 'dinners/2026-09-06');

  await assertSucceeds(
    setDoc(dinner, { cookUserId: 'sam', dinnerName: 'Soup' }),
  );
  await assertSucceeds(
    setDoc(dinner, { cookUserId: 'alex', dinnerName: null }, { merge: true }),
  );
  const savedDinner = await assertSucceeds(getDoc(dinner));
  assert.equal(savedDinner.data().cookUserId, 'alex');
  assert.equal(savedDinner.data().dinnerName, null);
});

test('approved members can delete shared dinner documents', async () => {
  const firestore = testEnvironment.authenticatedContext('alex').firestore();
  const dinner = doc(firestore, 'dinners/2026-09-05');

  await assertSucceeds(deleteDoc(dinner));
  const deletedDinner = await assertSucceeds(getDoc(dinner));
  assert.equal(deletedDinner.exists(), false);
});

test('approved members can read, create, and delete shared suggestions', async () => {
  const firestore = testEnvironment.authenticatedContext('alex').firestore();
  const suggestion = doc(firestore, 'suggestions/leftovers');
  const newSuggestion = doc(firestore, 'suggestions/new-suggestion');

  const existing = await assertSucceeds(getDoc(suggestion));
  const suggestions = await assertSucceeds(
    getDocs(collection(firestore, 'suggestions')),
  );
  assert.equal(existing.data().text, 'Use leftover vegetables');
  assert.equal(suggestions.size, 1);

  await assertSucceeds(
    setDoc(newSuggestion, {
      text: 'Try making dumplings',
      createdAt: serverTimestamp(),
    }),
  );
  await assertSucceeds(deleteDoc(suggestion));
  const deletedSuggestion = await assertSucceeds(getDoc(suggestion));
  assert.equal(deletedSuggestion.exists(), false);
});

test('approved members cannot create malformed suggestions', async () => {
  const firestore = testEnvironment.authenticatedContext('alex').firestore();

  await assertFails(
    setDoc(doc(firestore, 'suggestions/blank'), {
      text: '  ',
      createdAt: serverTimestamp(),
    }),
  );
  await assertFails(
    setDoc(doc(firestore, 'suggestions/too-long'), {
      text: 'a'.repeat(501),
      createdAt: serverTimestamp(),
    }),
  );
  await assertFails(
    setDoc(doc(firestore, 'suggestions/invalid-time'), {
      text: 'Try making dumplings',
      createdAt: Timestamp.fromDate(new Date('2026-09-05T00:00:00Z')),
    }),
  );
});

test('approved members cannot write malformed dinners', async () => {
  const firestore = testEnvironment.authenticatedContext('alex').firestore();

  await assertFails(
    setDoc(doc(firestore, 'dinners/not-a-date'), {
      cookUserId: 'alex',
      dinnerName: null,
    }),
  );
  await assertFails(
    setDoc(doc(firestore, 'dinners/2026-09-06'), {
      cookUserId: 'not-a-member',
      dinnerName: null,
    }),
  );
  await assertFails(
    setDoc(doc(firestore, 'dinners/2026-09-06'), {
      cookUserId: 'alex',
      dinnerName: '',
    }),
  );
  await assertFails(
    setDoc(doc(firestore, 'dinners/2026-09-06'), {
      cookUserId: 'alex',
      dinnerName: null,
      unexpected: true,
    }),
  );
  await assertFails(deleteDoc(doc(firestore, 'dinners/not-a-date')));
});

test('clients cannot create, update, or delete member documents', async () => {
  const firestore = testEnvironment.authenticatedContext('alex').firestore();

  await assertFails(
    setDoc(doc(firestore, 'members/new-member'), { displayName: 'New' }),
  );
  await assertFails(
    updateDoc(doc(firestore, 'members/alex'), { displayName: 'Changed' }),
  );
  await assertFails(deleteDoc(doc(firestore, 'members/alex')));
});
