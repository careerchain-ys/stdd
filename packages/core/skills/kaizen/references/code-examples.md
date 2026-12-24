# Kaizen code examples

Detailed code examples for the 4 pillars in SKILL.md.

## Contents

- [Continuous improvement examples](#continuous-improvement-examples)
- [Poka-Yoke examples](#poka-yoke-examples)
- [JIT/YAGNI examples](#jityagni-examples)

---

## Continuous improvement examples

### Incremental refactoring

```typescript
// Iteration 1: make it work first
const calculateTotal = (items: Item[]) => {
  let total = 0;
  for (let i = 0; i < items.length; i++) {
    total += items[i].price * items[i].quantity;
  }
  return total;
};

// Iteration 2: make it clear (refactor)
const calculateTotal = (items: Item[]): number => {
  return items.reduce((total, item) => {
    return total + (item.price * item.quantity);
  }, 0);
};

// Iteration 3: make it robust (add validation)
const calculateTotal = (items: Item[]): number => {
  if (!items?.length) return 0;

  return items.reduce((total, item) => {
    if (item.price < 0 || item.quantity < 0) {
      throw new Error('Price and quantity must be non-negative');
    }
    return total + (item.price * item.quantity);
  }, 0);
};
```

Each step is complete and testable. Do not try to do everything at once.

### Bad example: trying to do everything at once

```typescript
const calculateTotal = (items: Item[]): number => {
  if (!items?.length) return 0;
  const validItems = items.filter(item => {
    if (item.price < 0) throw new Error('Negative price');
    if (item.quantity < 0) throw new Error('Negative quantity');
    return item.quantity > 0;
  });
  // Caching, logging, and currency conversion all at once...
  return validItems.reduce(...);
};
```

---

## Poka-Yoke examples

### Preventing errors with the type system

```typescript
// Bad: managing state with a string
type OrderBad = {
  status: string; // "pending", "PENDING", "pnding": anything goes
  total: number;
};

// Good: constrain with a union type
type OrderStatus = 'pending' | 'processing' | 'shipped' | 'delivered';
type Order = {
  status: OrderStatus;
  total: number;
};

// Better: enforce the data that each state needs
type Order =
  | { status: 'pending'; createdAt: Date }
  | { status: 'processing'; startedAt: Date; estimatedCompletion: Date }
  | { status: 'shipped'; trackingNumber: string; shippedAt: Date }
  | { status: 'delivered'; deliveredAt: Date; signature: string };
// trackingNumber becomes required in the shipped state
```

### Validating at the boundary

```typescript
// Bad: used before validation
const processPayment = (amount: number) => {
  const fee = amount * 0.03; // used before validation
  if (amount <= 0) throw new Error('Invalid amount');
};

// Good: validate at the boundary; safe from there on
const processPayment = (amount: number) => {
  if (amount <= 0) {
    throw new Error('Payment amount must be positive');
  }
  const fee = amount * 0.03;
};
```

### Guard clauses (early return)

```typescript
const processUser = (user: User | null) => {
  if (!user) {
    logger.error('User not found');
    return;
  }

  if (!user.email) {
    logger.error('User email missing');
    return;
  }

  if (!user.isActive) {
    logger.info('User inactive, skipping');
    return;
  }

  // Reaching here guarantees that user is valid and active
  sendEmail(user.email, 'Welcome!');
};
```

### Preventing configuration errors

```typescript
// Bad: optional, and not checked at startup
type ConfigBad = {
  apiKey?: string;
  timeout?: number;
};

// Good: required, and validated at startup
type Config = {
  apiKey: string;
  timeout: number;
};

const loadConfig = (): Config => {
  const apiKey = process.env.API_KEY;
  if (!apiKey) {
    throw new Error('API_KEY environment variable required');
  }
  return { apiKey, timeout: 5000 };
};

// Fails at app startup (not during a request)
const config = loadConfig();
```

---

## JIT/YAGNI examples

### Over-engineering

```typescript
// Bad: over-engineered because "we might need it someday"
interface LogTransport {
  write(level: LogLevel, message: string, meta?: LogMetadata): Promise<void>;
}
class ConsoleTransport implements LogTransport { /* ... */ }
class FileTransport implements LogTransport { /* ... */ }
class RemoteTransport implements LogTransport { /* ... */ }
class Logger {
  private transports: LogTransport[] = [];
  private queue: LogEntry[] = [];
  // 200 lines of code...
}

// Good: only what is needed now
const logError = (error: Error) => {
  console.error(error.message);
};
```

### Adding complexity step by step

```typescript
// Step 1: start simple
const formatCurrency = (amount: number): string => {
  return `$${amount.toFixed(2)}`;
};

// Step 2: respond when requirements grow (multiple currencies)
const formatCurrency = (amount: number, currency: string): string => {
  const symbols = { USD: '$', EUR: '€', GBP: '£' };
  return `${symbols[currency]}${amount.toFixed(2)}`;
};

// Step 3: when requirements grow further (locale support)
const formatCurrency = (amount: number, locale: string): string => {
  return new Intl.NumberFormat(locale, {
    style: 'currency',
    currency: locale === 'en-US' ? 'USD' : 'EUR',
  }).format(amount);
};
```

### Premature abstraction

```typescript
// Bad: building a generic framework for 1 place of use
abstract class BaseCRUDService<T> {
  abstract getAll(): Promise<T[]>;
  abstract getById(id: string): Promise<T>;
  abstract create(data: Partial<T>): Promise<T>;
  abstract update(id: string, data: Partial<T>): Promise<T>;
  abstract delete(id: string): Promise<void>;
}
class GenericRepository<T> { /* 300 lines */ }

// Good: only the functions needed now
const getUsers = async (): Promise<User[]> => {
  return db.query('SELECT * FROM users');
};

const getUserById = async (id: string): Promise<User | null> => {
  return db.query('SELECT * FROM users WHERE id = $1', [id]);
};
// Consider abstracting once the same pattern appears in 3 or more places
```
