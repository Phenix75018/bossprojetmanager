/** Only the authenticated owner may change or synchronize a study or project. */
export function canEditStudy(ownerId: string | null | undefined, userId: string | null | undefined) {
  return Boolean(ownerId && userId && ownerId === userId);
}
/** A public share link is accepted only with an opaque UUID token. */
export function isStudyShareToken(token: string | undefined) {
  return /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(token ?? "");
}
