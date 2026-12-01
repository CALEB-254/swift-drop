/**
 * Role → landing route mapping used by ProtectedRoute.
 * Kept pure so the redirect logic is unit testable.
 */
export type AppRole = "sender" | "agent" | "admin" | "rider";

export const roleHome = (role: AppRole | string | null | undefined): string => {
  switch (role) {
    case "admin":
      return "/admin";
    case "agent":
      return "/agent";
    case "rider":
      return "/rider";
    case "sender":
      return "/sender";
    default:
      return "/auth/login";
  }
};

/** Returns the path to redirect to, or null when access is allowed. */
export const resolveRoleRedirect = (
  role: AppRole | string | null | undefined,
  requiredRole?: AppRole,
): string | null => {
  if (!requiredRole) return null;
  if (!role) return "/auth/login";
  return role === requiredRole ? null : roleHome(role);
};
