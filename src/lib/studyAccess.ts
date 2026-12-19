/** Only the authenticated owner may change or synchronize a study or project. */
export function canEditStudy(ownerId: string | null | undefined, userId: string | null | undefined) {
  return Boolean(ownerId && userId && ownerId === userId);
}
export function normalizeStudyEmail(email: string) {
  const value = email.trim().toLowerCase();
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value)) throw new Error("Saisissez une adresse e-mail valide");
  return value;
}
