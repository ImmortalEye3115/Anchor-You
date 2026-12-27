import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { SyncModule } from '../sync/sync.module';
import { LockGuard } from './lock.guard';
import { LocksController } from './locks.controller';
import { LocksService } from './locks.service';

@Module({
  imports: [AuthModule, SyncModule],
  controllers: [LocksController],
  providers: [LocksService, LockGuard],
  exports: [LocksService, LockGuard],
})
export class LocksModule {}
