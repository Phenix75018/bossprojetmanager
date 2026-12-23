import { describe, expect, it } from "vitest";
import { canEditStudy, isStudyShareToken } from "./studyAccess";
describe("study read access", () => {
  it("allows only the owner to edit", () => {
    expect(canEditStudy("owner", "owner")).toBe(true);
    expect(canEditStudy("owner", "colleague")).toBe(false);
    expect(canEditStudy(undefined, undefined)).toBe(false);
  });
  it("accepts an opaque link token", () => expect(isStudyShareToken("11111111-1111-4111-8111-111111111111")).toBe(true));
  it("rejects missing and malformed link tokens", () => {
    expect(isStudyShareToken(undefined)).toBe(false);
    expect(isStudyShareToken("invalid-link")).toBe(false);
  });
});
