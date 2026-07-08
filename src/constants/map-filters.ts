export const MAP_FILTER_CHIPS = [
  '현지인 추천',
  '가성비',
  '고기국수',
  '흑돼지',
] as const;

export type MapFilterChip = (typeof MAP_FILTER_CHIPS)[number];
