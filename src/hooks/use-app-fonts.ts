import Ionicons from '@expo/vector-icons/Ionicons';
import { useFonts } from 'expo-font';

import { AppFonts } from '@/constants/fonts';

export function useAppFonts() {
  return useFonts({
    ...Ionicons.font,
    [AppFonts.regular]: require('@/assets/fonts/Pretendard-Regular.otf'),
    [AppFonts.medium]: require('@/assets/fonts/Pretendard-Medium.otf'),
    [AppFonts.semiBold]: require('@/assets/fonts/Pretendard-SemiBold.otf'),
    [AppFonts.bold]: require('@/assets/fonts/Pretendard-Bold.otf'),
  });
}
