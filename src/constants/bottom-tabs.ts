import type { ComponentProps } from 'react';

import type Ionicons from '@expo/vector-icons/Ionicons';

type IoniconName = ComponentProps<typeof Ionicons>['name'];

type TabIconSet = {
  focused: IoniconName;
  default: IoniconName;
};

export const BOTTOM_TABS = [
  {
    name: 'index',
    href: '/',
    label: '지도',
    icon: {
      focused: 'map',
      default: 'map-outline',
    },
  },
  {
    name: 'menu-search',
    href: '/menu-search',
    label: '메뉴탐색',
    icon: {
      focused: 'restaurant',
      default: 'restaurant-outline',
    },
  },
  {
    name: 'ai-recommend',
    href: '/ai-recommend',
    label: 'AI 추천',
    icon: {
      focused: 'sparkles',
      default: 'sparkles-outline',
    },
  },
  {
    name: 'my',
    href: '/my',
    label: 'MY',
    icon: {
      focused: 'person',
      default: 'person-outline',
    },
  },
] as const satisfies ReadonlyArray<{
  name: string;
  href: string;
  label: string;
  icon: TabIconSet;
}>;

export type BottomTabName = (typeof BOTTOM_TABS)[number]['name'];
export type BottomTabIconSet = TabIconSet;
