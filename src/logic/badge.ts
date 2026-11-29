/**
 * A game's achievements badge. From Forma 1.46 it reads what Forma stored, so a list makes no
 * request to RetroAchievements for each game it lands on. From an older Forma it asks
 * RetroAchievements, as before.
 */

/** What a badge shows. */
export interface Badge {
  earned: number;
  total: number;
}

/** The SDK's `ra`, as much as a badge needs: `progress` from SDK 1.46. */
export interface RaForBadge {
  game: (id: number) => Promise<{ data: { earned: number; achievementCount: number } }>;
  progress?: (id: number) => Promise<{ achievements: number; earned: number } | null>;
}

export async function badge(ra: RaForBadge, id: number): Promise<Badge | null> {
  if (ra.progress) {
    const stored = await ra.progress(id);
    return stored && { earned: stored.earned, total: stored.achievements };
  }
  const { data } = await ra.game(id);
  return { earned: data.earned, total: data.achievementCount };
}
