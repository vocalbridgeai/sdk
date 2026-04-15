import { describe, it, expect } from "vitest";
import { TranscriptAccumulator } from "../transcript";

describe("TranscriptAccumulator", () => {
  it("starts empty", () => {
    const acc = new TranscriptAccumulator();
    expect(acc.getAll()).toEqual([]);
  });

  it("accumulates entries", () => {
    const acc = new TranscriptAccumulator();
    acc.add({ role: "user", text: "Hello", timestamp: 1000 });
    acc.add({ role: "agent", text: "Hi there!", timestamp: 1001 });

    expect(acc.getAll()).toEqual([
      { role: "user", text: "Hello", timestamp: 1000 },
      { role: "agent", text: "Hi there!", timestamp: 1001 },
    ]);
  });

  it("clears all entries", () => {
    const acc = new TranscriptAccumulator();
    acc.add({ role: "user", text: "Hello", timestamp: 1000 });
    acc.clear();

    expect(acc.getAll()).toEqual([]);
  });
});
