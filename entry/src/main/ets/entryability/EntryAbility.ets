import { UIAbility } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';

export default class EntryAbility extends UIAbility {
  onWindowStageCreate(stage: window.WindowStage): void {
    try {
      stage.loadContent('pages/Index').catch(() => {
        console.error('Unable to load TripSplit home page');
      });
    } catch {
      console.error('Unable to initialize TripSplit window');
    }
  }
}
