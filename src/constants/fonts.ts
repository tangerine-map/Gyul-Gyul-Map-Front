export const AppFonts = {
  regular: 'Pretendard-Regular',
  medium: 'Pretendard-Medium',
  semiBold: 'Pretendard-SemiBold',
  bold: 'Pretendard-Bold',
} as const;

export type AppFontWeight = 400 | 500 | 600 | 700;

export function getAppFontFamily(weight: AppFontWeight = 500): string {
  switch (weight) {
    case 400:
      return AppFonts.regular;
    case 500:
      return AppFonts.medium;
    case 600:
      return AppFonts.semiBold;
    case 700:
      return AppFonts.bold;
  }
}
