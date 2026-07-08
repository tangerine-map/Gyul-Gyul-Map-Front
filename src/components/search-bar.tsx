import Ionicons from '@expo/vector-icons/Ionicons';
import { StyleSheet, TextInput, View, type TextInputProps } from 'react-native';

import { getAppFontFamily } from '@/constants/fonts';
import { Spacing } from '@/constants/theme';
import { useTheme } from '@/hooks/use-theme';

type SearchBarProps = TextInputProps;

export function SearchBar({
  placeholder = '제주 맛집, 지역, 음식 검색',
  style,
  ...props
}: SearchBarProps) {
  const theme = useTheme();

  return (
    <View
      style={[
        styles.container,
        {
          borderColor: theme.backgroundElement,
          backgroundColor: theme.background,
        },
      ]}>
      <Ionicons name="search-outline" size={18} color={theme.textSecondary} />
      <TextInput
        placeholder={placeholder}
        placeholderTextColor={theme.textSecondary}
        style={[styles.input, { color: theme.text }, style]}
        {...props}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: Spacing.two,
    borderWidth: 1,
    borderRadius: 999,
    paddingVertical: Spacing.two,
    paddingHorizontal: Spacing.three,
  },
  input: {
    flex: 1,
    fontSize: 14,
    lineHeight: 20,
    fontFamily: getAppFontFamily(500),
    padding: 0,
  },
});
