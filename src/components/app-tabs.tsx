import { Tabs, TabList, TabSlot, TabTrigger } from 'expo-router/ui';
import { StyleSheet, View } from 'react-native';

import { BottomTabBarShell, TabItem } from '@/components/bottom-tab-bar';
import { BOTTOM_TABS } from '@/constants/bottom-tabs';

export default function AppTabs() {
  return (
    <View style={styles.container}>
      <Tabs>
        <TabSlot style={styles.content} />
        <TabList asChild>
          <BottomTabBarShell>
            {BOTTOM_TABS.map((tab) => (
              <TabTrigger key={tab.name} name={tab.name} href={tab.href} asChild>
                <TabItem label={tab.label} icon={tab.icon} />
              </TabTrigger>
            ))}
          </BottomTabBarShell>
        </TabList>
      </Tabs>
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
  },
  content: {
    flex: 1,
  },
});
