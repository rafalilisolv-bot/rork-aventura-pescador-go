import { afterAll, beforeAll, expect, test } from "bun:test";
import { createTestDatabase } from "./rls-harness";

let db: Awaited<ReturnType<typeof createTestDatabase>>;
const alice = { userId: "usr_alice" }, bob = { userId: "usr_bob" };

beforeAll(async () => {
  db = await createTestDatabase({
    auth: "rork",
    setup: `alter table storage.buckets add column if not exists file_size_limit int, add column if not exists allowed_mime_types text[];`,
  });
  await db.admin("insert into saves (user_id, data) values ('usr_alice', '{}')");
  await db.admin("insert into posts (user_id, nickname, kind, body) values ('usr_alice','Alice','dica','oi'), ('usr_alice','Alice','meme','oculto')");
  await db.admin("update posts set hidden = true where body = 'oculto'");
});
afterAll(async () => { await db?.close?.(); });

test("progresso é só do dono", async () => {
  await db.as(alice, async (q) => expect(rows(await q("select * from saves"))).toHaveLength(1));
  await db.as(bob, async (q) => expect(rows(await q("select * from saves"))).toHaveLength(0));
  await db.as("anon", async (q) => expect(rows(await q("select * from saves"))).toHaveLength(0));
  await expect(db.as(bob, (q) => q("insert into saves (user_id, data) values ('usr_carol','{}')"))).rejects.toThrow("row-level security");
});

test("publicações: logado lê, visitante e ocultas não; escrita direta é recusada", async () => {
  await db.as(bob, async (q) => expect(rows(await q("select * from posts"))).toHaveLength(1));
  await db.as("anon", async (q) => expect(rows(await q("select * from posts"))).toHaveLength(0));
  await expect(db.as(bob, (q) => q("insert into posts (user_id, nickname, kind) values ('usr_bob','Bob','dica')"))).rejects.toThrow("row-level security");
  await expect(db.as(alice, (q) => q("insert into profiles (user_id, nickname) values ('usr_alice','Alice')"))).rejects.toThrow("row-level security");
});

test("bloqueio esconde as publicações do bloqueado", async () => {
  await db.as(bob, async (q) => {
    await q("insert into blocks (blocked_id) values ('usr_alice')");
    expect(rows(await q("select * from posts"))).toHaveLength(0);
  });
});

function rows(r: unknown): unknown[] {
  return Array.isArray(r) ? r : (r as { rows: unknown[] }).rows;
}
