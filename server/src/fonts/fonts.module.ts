import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { PreferencesModule } from '../preferences/preferences.module';
import { FontsController } from './fonts.controller';
import { FontsService } from './fonts.service';

@Module({
  imports: [AuthModule, PreferencesModule],
  controllers: [FontsController],
  providers: [FontsService],
})
export class FontsModule {}
