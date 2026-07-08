import { ScrollView, StyleSheet } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { Chip } from '@/components/chip';
import { SearchBar } from '@/components/search-bar';
import { ThemedView } from '@/components/themed-view';
import { MAP_FILTER_CHIPS } from '@/constants/map-filters';
import { Spacing } from '@/constants/theme';

export function MapTopPanel() {
  const insets = useSafeAreaInsets();

  return (
    <ThemedView style={[styles.panel, { paddingTop: insets.top + Spacing.three }]}>
      <SearchBar />
      <ScrollView
        horizontal
        showsHorizontalScrollIndicator={false}
        contentContainerStyle={styles.chipRow}>
        {MAP_FILTER_CHIPS.map((label) => (
          <Chip key={label} label={label} />
        ))}
      </ScrollView>
    </ThemedView>
  );
}

const styles = StyleSheet.create({
  panel: {
    paddingBottom: Spacing.three,
    paddingHorizontal: Spacing.three,
    gap: Spacing.two,
  },
  chipRow: {
    flexDirection: 'row',
    gap: Spacing.two,
  },
});
