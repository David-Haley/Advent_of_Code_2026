with Ada.Text_IO; use Ada.Text_IO;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO.Unbounded_IO; use Ada.Text_IO.Unbounded_IO;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Containers.Ordered_Maps;
with DJH.Execution_Time; use DJH.Execution_Time;

procedure December_09 is

   type Traces is (Horizontal, Vertical, Damaged, Above_Left, Above_Right,
     Below_Left, Below_Right, Blocked);

   subtype Ordinates is Natural; -- Provides a guard band one element wide.
   type Coordinates is record
      X, Y : Ordinates;
   end record; -- Coordinates

   function "<" (Left, Right : Coordinates) return Boolean is
      (Left.X < Right.X or else (Left.X = Right.X and then Left.Y < Right.Y));

   package PCBs is new Ada.Containers.Ordered_Maps (Coordinates, Traces);
   use PCBs;

   subtype Micro_Seconds is Long_Long_Integer range
     0 .. Long_Long_Integer'Last;

   procedure Read_Input (PCB : out PCBs.Map) is

      Input_File : File_Type;
      Text : Unbounded_String;
      Y : Ordinates := 1;
      Trace : Traces;

   begin -- Read_Input
      if Argument_Count = 0 then
         Open (Input_File, In_File, "december_09.txt");
      else
         Open (Input_File, In_File, Argument (1));
      end if; -- Argument_Count = 0
      Clear (PCB);
      while not End_Of_File (Input_File) loop
         Get_Line (Input_File, Text);
         for X in Positive range 1 .. Length (Text) loop
            case Element (Text, X) is
               when '-' =>
                  Trace := Horizontal;
               when '|' =>
                  Trace := Vertical;
               when '.' =>
                  Trace := Damaged;
               when '#' =>
                  Trace := Blocked;
               when 'F' =>
                  Trace := Below_Right;
               when '7' =>
                  Trace := Below_Left;
               when 'L' =>
                  Trace := Above_Right;
               when 'J' =>
                  Trace := Above_Left;
               when others =>
                  raise Data_Error with "Found illegal character '" &
                    Element (Text, X) & "' at (" & X'Img & ',' & Y'Img & ')';
            end case; -- Element (Text, X)
            Insert (PCB, (X, Y), Trace);
         end loop; -- X in positive range 1 .. Length (Text)
         Y := @ + 1;
      end loop; -- not End_Of_File (Input_File)
      Close (Input_File);
   end Read_Input;

   procedure Repair (PCB : in out PCBs.Map) is

      --  The repair logic is as followe:
      --  Only damaged positions can be repaired.
      --  If there are exact 2 adjacent "open" connections then the trace type
      --  can be resolved.
      --  If there are exactly 2 adjacent "blocked" positions then the trace
      --  type can be resolved.
      --  Repeatebly scan through the PCB unt there are no changes.

      function Above (Position : in Coordinates) return Coordinates is
         ((Position.X, Position.Y - 1));

      function Below (Position : in Coordinates) return Coordinates is
         ((Position.X, Position.Y + 1));

      function Left (Position : in Coordinates) return Coordinates is
         ((Position.X - 1, Position.Y));

      function Right (Position : in Coordinates) return Coordinates is
         ((Position.X + 1, Position.Y));

      function Is_Blocked_Above (PCB : in PCBs.Map;
                                 P_In : in Coordinates) return Boolean is

         P : constant Coordinates := Above (P_In);

      begin -- Is_Blocked_Above
         if Contains (PCB, P) then
            return PCB (P) = Blocked or else PCB (P) = Horizontal or else
              PCB (P) = Above_Left or else PCB (P) = Above_Right;
         else
            return True;
         end if; -- Contains (PCB, P)
      end Is_Blocked_Above;

      function Is_Blocked_Below (PCB : in PCBs.Map;
                                 P_In : in Coordinates) return Boolean is

         P : constant Coordinates := Below (P_In);

      begin -- Is_Blocked_Below
         if Contains (PCB, P) then
            return PCB (P) = Blocked or else PCB (P) = Horizontal or else
              PCB (P) = Below_Left or else PCB (P) = Below_Right;
         else
            return True;
         end if; -- Contains (PCB, P)
      end  Is_Blocked_Below;

      function Is_Blocked_Left (PCB : in PCBs.Map;
                                P_In : in Coordinates) return Boolean is

         P : constant Coordinates := Left (P_In);

      begin -- Is_Blocked_Left
         if Contains (PCB, P) then
            return PCB (P) = Blocked or else PCB (P) = Vertical or else
              PCB (P) = Above_Left or else PCB (P) = Below_Left;
         else
            return True;
         end if; -- Contains (PCB, P)
      end  Is_Blocked_Left;

      function Is_Blocked_Right (PCB : in PCBs.Map;
                                 P_In : in Coordinates) return Boolean is

         P : constant Coordinates := Right (P_In);

      begin -- Is_Blocked_Right
         if Contains (PCB, P) then
            return PCB (P) = Blocked or else PCB (P) = Vertical or else
              PCB (P) = Above_Right or else PCB (P) = Below_Right;
         else
            return True;
         end if; -- Contains (PCB, P)
      end  Is_Blocked_Right;

      function Is_Open_Above (PCB : in PCBs.Map;
                              P_In : in Coordinates) return Boolean is

         P : constant Coordinates := Above (P_In);

      begin -- Is_Open_Above
         if Contains (PCB, P) then
            return PCB (P) = Vertical or else PCB (P) = Below_Left or else
              PCB (P) = Below_Right;
         else
            return False;
         end if; -- Contains (PCB, P)
      end  Is_Open_Above;

      function Is_Open_Below (PCB : in PCBs.Map;
                              P_In : in Coordinates) return Boolean is

         P : constant Coordinates := Below (P_In);

      begin -- Is_Open_Below
         if Contains (PCB, P) then
            return PCB (P) = Vertical or else PCB (P) = Above_Left or else
              PCB (P) = Above_Right;
         else
            return False;
         end if; -- Contains (PCB, P)
      end  Is_Open_Below;

      function Is_Open_Left (PCB : in PCBs.Map;
                             P_In : in Coordinates) return Boolean is

         P : constant Coordinates := Left (P_In);

      begin -- Is_Open_Left
         if Contains (PCB, P) then
            return PCB (P) = Horizontal or else PCB (P) = Above_Right or else
              PCB (P) = Below_Right;
         else
            return False;
         end if; -- Contains (PCB, P)
      end  Is_Open_Left;

      function Is_Open_Right (PCB : in PCBs.Map;
                              P_In : in Coordinates) return Boolean is

         P : constant Coordinates := Right (P_In);

      begin -- Is_Open_Right
         if Contains (PCB, P) then
            return PCB (P) = Horizontal or else PCB (P) = Above_Left or else
              PCB (P) = Below_Left;
         else
            return False;
         end if; -- Contains (PCB, P)
      end  Is_Open_Right;

      Progress : Boolean;
      Incomplete : Boolean := False;
      P : Coordinates;

   begin -- Repair
      loop -- Do repair
         Progress := False;
         for I in Iterate (PCB) loop
            if Element (I) = Damaged then
               P := Key (I);
               --  Horizontal repair
               if Is_Open_Left (PCB, P) and then Is_Open_Right (PCB, P) then
                  PCB (P) := Horizontal;
                  Progress := True;
               elsif Is_Blocked_Above (PCB, P) and then
                 Is_Blocked_Below (PCB, P)
               then
                  PCB (P) := Horizontal;
                  Progress := True;
               --  Vertical repair
               elsif Is_Open_Above (PCB, P) and then Is_Open_Below (PCB, P)
               then
                  PCB (P) := Vertical;
                  Progress := True;
               elsif Is_Blocked_Left (PCB, P) and then
                 Is_Blocked_Right (PCB, P)
               then
                  PCB (P) := Vertical;
                  Progress := True;
               --  Above_Left repair
               elsif Is_Open_Above (PCB, P) and then Is_Open_Left (PCB, P) then
                  PCB (P) := Above_Left;
                  Progress := True;
               elsif Is_Blocked_Below (PCB, P) and then
                 Is_Blocked_Right (PCB, P)
               then
                  PCB (P) := Above_Left;
                  Progress := True;
               --  Above_Right repair
               elsif Is_Open_Above (PCB, P) and then
                 Is_Open_Right (PCB, P)
               then
                  PCB (P) := Above_Right;
                  Progress := True;
               elsif Is_Blocked_Below (PCB, P) and then
                 Is_Blocked_Left (PCB, P)
               then
                  PCB (P) := Above_Right;
                  Progress := True;
               --  Below_Left repair
               elsif Is_Open_Below (PCB, P) and then Is_Open_Left (PCB, P) then
                  PCB (P) := Below_Left;
                  Progress := True;
               elsif Is_Blocked_Above (PCB, P) and then
                 Is_Blocked_Right (PCB, P)
               then
                  PCB (P) := Below_Left;
                  Progress := True;
               --  Below_Right repair
               elsif Is_Open_Below (PCB, P) and then
                 Is_Open_Right (PCB, P)
               then
                  PCB (P) := Below_Right;
                  Progress := True;
               elsif Is_Blocked_Above (PCB, P) and then
                 Is_Blocked_Left (PCB, P)
               then
                  PCB (P) := Below_Right;
                  Progress := True;
               end if; -- Is_Open_Left (PCB, P) and then Is_Open_Right (PCB, P)
            end if; -- Element (I) = Damaged
         end loop; -- I in Iterate (PCB)
         exit when not Progress;
      end loop; -- Do repair
      for T of PCB loop
         Incomplete := @ or else T = Damaged;
      end loop; -- T of PCB
      if Incomplete then
         Put_Line ("Warning repair Incomplete");
      end if; -- Incomplete
   end Repair;

   function Time_Cost (PCB : in PCBs.Map) return Micro_Seconds is

      X_Limit : constant Ordinates := Last_Key (PCB).X;
      Y_Limit : constant Ordinates := Last_Key (PCB).Y;
      Result : Micro_Seconds := 0;
      Base_Time : Micro_Seconds;

   begin -- Time_Cost
      for Y in Ordinates range 1 .. Y_Limit loop
         for X in Ordinates range 1 .. X_Limit loop
            case PCB ((X, Y)) is
               when Horizontal =>
                  Base_Time := 3;
               when Vertical =>
                  Base_Time := 2;
               when Above_Left =>
                  Base_Time := 13;
               when Above_Right =>
                  Base_Time := 11;
               when Below_Left =>
                  Base_Time := 7;
               when Below_Right =>
                  Base_Time := 5;
               when others =>
                  Base_Time := 0;
            end case; -- PCB (X, Y)
            Result := @ + Base_Time * (Micro_Seconds (Y) +
              Micro_Seconds (X - 1) * 1000);
         end loop; -- X in Ordinates range 1 .. X_Limit
      end loop; -- Y in Ordinates range 1 .. Y_Limit
      return Result;
   end Time_Cost;

   procedure Put (PCB : in PCBs.Map) is

      X_Limit : constant Ordinates := Last_Key (PCB).X;
      Y_Limit : constant Ordinates := Last_Key (PCB).Y;

   begin -- Put
      for Y in Ordinates range 1 .. Y_Limit loop
         for X in Ordinates range 1 .. X_Limit loop
            case PCB ((X, Y)) is
               when Horizontal =>
                  Put ('-');
               when Vertical =>
                  Put ('|');
               when Damaged =>
                  Put ('.');
               when Above_Left =>
                  Put ('J');
               when Above_Right =>
                  Put ('L');
               when Below_Left =>
                  Put ('7');
               when Below_Right =>
                  Put ('F');
               when Blocked =>
                  Put ('#');
            end case; -- PCB (X, Y)
         end loop; -- X in Ordinates range 1 .. X_Limit
         New_Line;
      end loop; -- Y in Ordinates range 1 .. Y_Limit
      New_Line;
   end Put;

   PCB, New_PCB : PCBs.Map := PCBs.Empty_Map;

begin -- December_09
   Read_Input (PCB);
   New_PCB := Copy (PCB);
   Repair (New_PCB);
   Put (New_PCB);
   Put_Line ("Part One :" & Time_Cost (New_PCB)'Img);
   Put_CPU_Time;
   Put_Line ("Part Two :");
   Put_CPU_Time;
end December_09;
