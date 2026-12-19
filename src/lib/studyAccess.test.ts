import { describe, expect, it } from "vitest";
import { canEditStudy, normalizeStudyEmail } from "./studyAccess";
describe("study read access", () => {
  it("allows only the owner to edit", () => {
    expect(canEditStudy("owner", "owner")).toBe(true);
    expect(canEditStudy("owner", "colleague")).toBe(false);
    expect(canEditStudy(undefined, undefined)).toBe(false);
  });
  it("normalizes colleague email addresses", () => expect(normalizeStudyEmail("  Collegue@Example.fr ")).toBe("collegue@example.fr"));
  it("rejects invalid addresses", () => expect(() => normalizeStudyEmail("collegue")).toThrow());
});
