import { describe, expect, it, vi } from 'vitest';

import { badge } from './badge.js';

const game = vi.fn(() => Promise.resolve({ data: { earned: 1, achievementCount: 9 } }));

describe('badge', () => {
  it('reads what Forma stored, never asking RetroAchievements', async () => {
    game.mockClear();
    const progress = vi.fn((id: number) =>
      Promise.resolve(id === 1 ? { achievements: 20, earned: 5 } : null)
    );
    expect(await badge({ game, progress }, 1)).toEqual({ earned: 5, total: 20 });
    expect(await badge({ game, progress }, 2)).toBeNull();
    expect(game).not.toHaveBeenCalled();
  });

  it('asks RetroAchievements on a Forma from before stored progress', async () => {
    expect(await badge({ game }, 1)).toEqual({ earned: 1, total: 9 });
  });
});
