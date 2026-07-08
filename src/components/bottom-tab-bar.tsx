import Ionicons from '@expo/vector-icons/Ionicons';
import { type TabTriggerSlotProps } from 'expo-router/ui';
import { Pressable, StyleSheet, type ViewProps } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { ThemedText } from '@/components/themed-text';
import { ThemedView } from '@/components/themed-view';
import { type BottomTabIconSet } from '@/constants/bottom-tabs';
import { Spacing } from '@/constants/theme';
import { useTheme } from '@/hooks/use-theme';

export const TAB_BAR_HEIGHT = 56;

type TabItemProps = TabTriggerSlotProps & {
  label: string;
  icon: BottomTabIconSet;
};

export function TabItem({ label, icon, isFocused, ...props }: TabItemProps) {
  const theme = useTheme();
  const tintColor = isFocused ? theme.text : theme.textSecondary;

  return (
    <Pressable
      {...props}
      accessibilityRole="tab"
      accessibilityState={{ selected: isFocused }}
      accessibilityLabel={label}
      style={({ pressed }) => [styles.tabItem, pressed && styles.pressed]}>
      <Ionicons name={isFocused ? icon.focused : icon.default} size={22} color={tintColor} />
      <ThemedText
        type={isFocused ? 'smallBold' : 'small'}
        themeColor={isFocused ? 'text' : 'textSecondary'}
        style={styles.tabLabel}>
        {label}
      </ThemedText>
    </Pressable>
  );
}

export function BottomTabBarShell({ children, style, ...props }: ViewProps) {
  const insets = useSafeAreaInsets();
  const theme = useTheme();

  return (
    <ThemedView
      {...props}
      style={[
        styles.container,
        {
          paddingBottom: insets.bottom,
          borderTopColor: theme.backgroundElement,
        },
        style,
      ]}>
      {children}
    </ThemedView>
  );
}

const styles = StyleSheet.create({
  container: {
    borderTopWidth: StyleSheet.hairlineWidth,
    flexDirection: 'row',
    minHeight: TAB_BAR_HEIGHT,
  },
  tabItem: {
    flex: 1,
    justifyContent: 'center',
    alignItems: 'center',
    gap: Spacing.half,
    paddingTop: Spacing.one,
  },
  tabLabel: {
    textAlign: 'center',
  },
  pressed: {
    opacity: 0.7,
  },
});
