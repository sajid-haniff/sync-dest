import { test } from 'node:test';
import assert from 'node:assert/strict';
import { calculate } from '../src/calculator.js';
test('adds two numbers', () => assert.equal(calculate(2, 3), 5));
test('composes calculations', () => assert.equal(calculate(calculate(2, 3), 4), 9));
