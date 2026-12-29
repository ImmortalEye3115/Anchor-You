import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { NotesPinController } from './notes-pin.controller';
import { NotesPinService } from './notes-pin.service';

@Module({
  imports: [AuthModule],
  controllers: [NotesPinController],
  providers: [NotesPinService],
})
export class NotesPinModule {}
