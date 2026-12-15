with Ada.Text_IO; use Ada.Text_IO;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO.Unbounded_IO; use Ada.Text_IO.Unbounded_IO;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Containers; use Ada.Containers;
with Ada.Containers.Ordered_Maps;
with Ada.Containers.Ordered_Sets;
with Ada.Containers.Synchronized_Queue_Interfaces;
with Ada.Containers.Unbounded_Synchronized_Queues;
with DJH.Execution_Time; use DJH.Execution_Time;

procedure December_12 is

   subtype Room_Ids is Character;
   Top_Room : constant Room_Ids := 'T';

   subtype Ordinates is Natural; -- Provides a guard band one element wide.
   type Coordinates is record
      X, Y : Ordinates;
   end record; -- Coordinates

   function "<" (Left, Right : Coordinates) return Boolean is
      (Left.X < Right.X or else (Left.X = Right.X and then Left.Y < Right.Y));

   pragma Warnings (Off, "*not referenced*");
   type Directions is (Up, Down, Left, Right);
   pragma Warnings (On, "*not referenced*");
   subtype Offset_Ordinates is Integer range -1 .. 1;
   type Offset_Coordinates is record
      X, Y : Offset_Ordinates;
   end record; -- Offset_Coordinates
   Offset : constant array (Directions) of Offset_Coordinates :=
     [(0, -1), (0, 1), (-1, 0), (1, 0)];

   function "+" (Left : Coordinates;
                 Right : Offset_Coordinates) return Coordinates is
      ((Left.X + Right.X, Left.Y + Right.Y));

   package R_Room_Maps is new
     Ada.Containers.Ordered_Maps (Coordinates, Room_Ids);
   use R_Room_Maps;

   package M_Room_Maps is new Ada.Containers.Ordered_Sets (Coordinates);
   --  The set of all path elements in the mundane room.
   use M_Room_Maps;

   type Base_Rooms is record
      Recursive : R_Room_Maps.Map := R_Room_Maps.Empty_Map;
      Mundane : M_Room_Maps.Set := M_Room_Maps.Empty_Set;
   end record; -- Base_Rooms

   --  This stores the top level expansion
   package Room_Stores is new
     Ada.Containers.Ordered_Maps (Room_Ids, Base_Rooms);
   use Room_Stores;

   subtype Distances is Long_Long_Integer range 0 .. Long_Long_Integer'Last;

   type Path_Elements is record
      Exit_Y : Ordinates; -- Y ordinate of exit on right side of room
      Length : Distances := 0; -- count of path elements to cross room
   end record; -- Path_Elements

   --  The key is the Y ordinate of the entry point on the left
   package Path_Stores is new
     Ada.Containers.Ordered_Maps (Ordinates, Path_Elements);
   use Path_Stores;

   type Expanded_Rooms is record
      Recursive : R_Room_Maps.Map := R_Room_Maps.Empty_Map;
      Mundane : M_Room_Maps.Set := M_Room_Maps.Empty_Set;
      Path_Store : Path_Stores.Map := Path_Stores.Empty_Map;
   end record; -- Expanded_Rooms

   package Expanded_Stores is new
     Ada.Containers.Ordered_Maps (Room_Ids, Expanded_Rooms);
   use Expanded_Stores;

   procedure Read_Input (Room_Store : out Room_Stores.Map;
                         X_Size, Y_Size : out Ordinates) is

      --  Input format, repeated for each room:
      --
      --  Room "N":
      --  <blank>
      --  square grid of room names (recursive mode)
      --  <blank>
      --  square grid of '#' and '.' (mundane mode)
      --  <blank>
      --
      --  Coordinates start at 1, leaving 0 as a guard band; X and Y in
      --  Base_Rooms hold the room width and height.

      type Read_States is (Seek_Name, Seek_Recursive, In_Recursive,
                           In_Mundane);

      Room_Header : constant String := "Room """;

      procedure Store_Room (Name : Room_Ids; Room : Base_Rooms) is

      begin -- Store_Room
         if Contains (Room_Store, Name) then
            raise Program_Error with "Duplicate room """ & Name & """";
         end if; -- Contains (Room_Store, Name)
         Insert (Room_Store, Name, Room);
      end Store_Room;

      Input_File : File_Type;
      Text : Unbounded_String;
      State : Read_States := Seek_Name;
      Name : Room_Ids := ' ';
      Room : Base_Rooms;
      Y : Ordinates := 0;

   begin -- Read_Input
      X_Size := 0;
      Y_Size := 0;
      Room_Store := Room_Stores.Empty_Map;
      if Argument_Count = 0 then
         Open (Input_File, In_File, "december_12.txt");
      else
         Open (Input_File, In_File, Argument (1));
      end if; -- Argument_Count = 0
      while not End_Of_File (Input_File) loop
         Get_Line (Input_File, Text);
         case State is
            when Seek_Name =>
               if Length (Text) > Room_Header'Length and then
                 Slice (Text, 1, Room_Header'Length) = Room_Header
               then
                  Name := Element (Text, Room_Header'Length + 1);
                  Room := (others => <>);
                  State := Seek_Recursive;
               elsif Length (Text) > 0 then
                  raise Program_Error with "Expected room header, found """
                    & To_String (Text) & """";
               end if; -- Length (Text) > Room_Header'Length and then ...
            when Seek_Recursive =>
               if Length (Text) > 0 then
                  Y := 0;
                  State := In_Recursive;
               end if; -- Length (Text) > 0
            when In_Recursive | In_Mundane =>
               null;
         end case; -- State

         case State is
            when In_Recursive =>
               if Length (Text) = 0 then
                  if Y_Size = 0 then
                     Y_Size := Y;
                  end if; -- Y_Size = 0
                  Y := 0;
                  State := In_Mundane;
               else
                  Y := Y + 1;
                  if X_Size = 0 then
                     X_Size := Length (Text);
                  elsif X_Size /= Length (Text) then
                     raise Program_Error with "Room """ & Name &
                       """ recursive row" & Y'Img & " has inconsistent length";
                  end if; -- X_Size = 0
                  for X in Ordinates range 1 .. Length (Text) loop
                     Insert (Room.Recursive, (X, Y), Element (Text, X));
                  end loop; -- X in Ordinates range 1 .. Length (Text)
               end if; -- Length (Text) = 0
            when In_Mundane =>
               if Length (Text) = 0 then
                  if Y > 0 then
                     --  Blank line ends the mundane grid; a blank line
                     --  before any mundane rows is ignored.
                     if Y /= Y_Size then
                        raise Program_Error with "Room """ & Name &
                          """ mundane height differs from recursive height";
                     end if; -- Y /= Y_Size
                     Store_Room (Name, Room);
                     State := Seek_Name;
                  end if; -- Y > 0
               else
                  Y := Y + 1;
                  if Length (Text) /= X_Size then
                     raise Program_Error with "Room """ & Name &
                       """ mundane row" & Y'Img & " has inconsistent length";
                  end if; -- Length (Text) /= X_Size
                  for X in Ordinates range 1 .. Length (Text) loop
                     case Element (Text, X) is
                        when '.' =>
                           Insert (Room.Mundane, (X, Y));
                        when '#' =>
                           null;
                        when others =>
                           raise Program_Error with "Room """ & Name &
                             """ unexpected mundane character '" &
                             Element (Text, X) & "'";
                     end case; -- Element (Text, X)
                  end loop; -- X in Ordinates range 1 .. Length (Text)
               end if; -- Length (Text) = 0
            when Seek_Name | Seek_Recursive =>
               null;
         end case; -- State
      end loop; -- not End_Of_File (Input_File)
      Close (Input_File);
      --  The final room may not be followed by a blank line.
      if State = In_Mundane and then Y > 0 then
         if Y /= Y_Size then
            raise Program_Error with "Room """ & Name &
              """ mundane height differs from recursive height";
         end if; -- Y /= Y_Size
         Store_Room (Name, Room);
      elsif State /= Seek_Name then
         raise Program_Error with "Incomplete room """ & Name & """ at end";
      end if; -- State = In_Mundane and then Y > 0
      --  Every recursive template must only reference known rooms.
      for R in Iterate (Room_Store) loop
         for C in Iterate (Room_Store (R).Recursive) loop
            if not Contains (Room_Store, Element (C)) then
               raise Program_Error with "Room """ & Key (R) &
                 """ references unknown room """ & Element (C) & """";
            end if; -- not Contains (Room_Store, Element (C))
         end loop; -- C in Iterate (Room_Store (R).Recursive)
      end loop; -- R in Iterate (Room_Store)
   end Read_Input;

   procedure Expand (Room_Store : in Room_Stores.Map;
                     X_Size, Y_Size : in Ordinates;
                     Expanded_Store : out Expanded_Stores.Map) is

      --  It is intended to only construct on level of expansion. The deeper
      --  nesting will be managed by actual recursion, using the same expanded
      --  form at each level.

      X_Expanded : constant Ordinates := X_Size ** 2;
      Y_Expanded : constant Ordinates := Y_Size ** 2;

      procedure Expand_Room (Room_Store : in Room_Stores.Map;
                             Room_Id : in Room_Ids;
                             X_Size, Y_Size : in Ordinates;
                             Expanded : out Expanded_Rooms) is

         Base : Base_Rooms renames Room_Store (Room_Id);

      begin -- Expand_Room
         Clear (Expanded.Recursive);
         Clear (Expanded.Mundane);
         for Yb in Ordinates range 1 .. Y_Size loop
            for Xb in Ordinates range 1 .. X_Size loop
               declare -- Room being expanded
                  Xe, Ye : Ordinates;
                  Room : Base_Rooms renames
                    Room_Store (Base.Recursive ((Xb, Yb)));
               begin -- Room being expanded
                  for Y in Ordinates range 1 .. Y_Size loop
                     Ye := (Yb - 1) * Y_Size + Y;
                     for X in Ordinates range 1 .. X_Size loop
                        Xe := (Xb - 1) * X_Size + X;
                        Insert (Expanded.Recursive, (Xe, Ye),
                                Room.Recursive ((X, Y)));
                        if Contains (Room.Mundane, (X, Y)) then
                           Insert (Expanded.Mundane, (Xe, Ye));
                        end if; -- Contains (Room.Mundane, (X, Y))
                     end loop; -- X in Ordinates range 1 .. X_Size
                  end loop; -- Y in Ordinates range 1 .. Y_Size
               end; -- Room being expanded
            end loop; -- Xb in Ordinates range 1 .. X_Size
         end loop; -- Yb in Ordinates range 1 .. Y_Size
      end Expand_Room;

      procedure Find_Path (Expanded_Room : in out Expanded_Rooms;
                          Entrance : in Ordinates) is

         type Q_Elements is record
            Position : Coordinates;
            Distance : Distances := 0;
         end record; -- Q_Elements

         package Q_Int is new
           Ada.Containers.Synchronized_Queue_Interfaces (Q_Elements);

         package Queues is new
           Ada.Containers.Unbounded_Synchronized_Queues (Q_Int);
         use Queues;

         Visited : M_Room_Maps.Set := M_Room_Maps.Empty_Set;
         Search_Q : Queues.Queue;
         Current, Next : Q_Elements;
         Np : Coordinates;
         Found : Boolean := False;
         Path : Path_Elements;

      begin -- Find_Path
         Current.Position := (1, Entrance);
         Include (Visited, Current.Position);
         Search_Q.Enqueue (Current);
         while Search_Q.Current_Use > 0 and then not Found loop
            Search_Q.Dequeue (Current);
            Found := Current.Position.X = X_Expanded;
            if Found then
               Path.Exit_Y := Current.Position.Y;
               Path.Length := Current.Distance;
               Insert (Expanded_Room.Path_Store, Entrance, Path);
            else
               --  Contiue searching
               for Dn in Directions loop
                  Np := Current.Position + Offset (Dn);
                  if Contains (Expanded_Room.Mundane, Np) and then
                    not Contains (Visited, Np)
                  then
                     Next.Position := Np;
                     Next.Distance := Current.Distance + 1;
                     Include (Visited, Np);
                     Search_Q.Enqueue (Next);
                  end if; -- Contains (Expanded_Room.Mundane, Np) and then ...
               end loop; -- Dn in Directions
            end if; -- Found
         end loop; -- Search_Q.Current_Use > 0 and then not Found
      end Find_Path;

      Empty_Room : Expanded_Rooms; -- Initialisation makes a room empty;

   begin -- Expand
      Clear (Expanded_Store);
      for R in Iterate (Room_Store) loop
         Insert (Expanded_Store, Key (R), Empty_Room);
         Expand_Room (Room_Store, Key (R), X_Size, Y_Size,
                      Expanded_Store (Key (R)));
         for Y in Ordinates range 1 .. Y_Expanded loop
            if Contains (Expanded_Store (Key (R)).Mundane, (1, Y)) then
               Find_Path (Expanded_Store (Key (R)), Y);
            end if; -- Contains (Expanded_Store (Key (R)).Mundane, (1, Y))
         end loop; -- Y in Ordinates range 1 .. Y_Expanded
      end loop; -- R in Iterate (Room_Store)
   end Expand;

   procedure Put (Room_Store : in Room_Stores.Map;
                  X_Size, Y_Size : Ordinates) is
      --  Displays the rooms in the same format as the input file.

   begin -- Put
      for R in Iterate (Room_Store) loop
         declare -- declare Room
            Room : Base_Rooms renames Room_Store (R);
         begin -- declare Room
            New_Line;
            Put_Line ("Room """ & Key (R) & """:");
            New_Line;
            for Y in Ordinates range 1 .. Y_Size loop
               for X in Ordinates range 1 .. X_Size loop
                  Put (Element (Room.Recursive, (X, Y)));
               end loop; -- X in Ordinates range 1 .. X_Size
               New_Line;
            end loop; -- Y in Ordinates range 1 .. Y_Size
            New_Line;
            for Y in Ordinates range 1 .. Y_Size loop
               for X in Ordinates range 1 .. X_Size loop
                  if Contains (Room.Mundane, (X, Y)) then
                     Put ('.');
                  else
                     Put ('#');
                  end if; -- Contains (Room.Mundane, (X, Y))
               end loop; -- X in Ordinates range 1 .. X_Size
               New_Line;
            end loop; -- Y in Ordinates range 1 .. Y_Size
            Put_Line ("X :" & X_Size'Img & " Y :" & Y_Size'Img);
         end; -- declare Room
      end loop; -- R in Iterate (Room_Store)
   end Put;

   procedure Put (Expanded_Store : Expanded_Stores.Map;
                  X_Size, Y_Size : Ordinates) is
      --  Displays the expanded rooms in the a similar format to the input.
      --  form at each level.

      X_Expanded : constant Ordinates := X_Size ** 2;
      Y_Expanded : constant Ordinates := Y_Size ** 2;

   begin -- Put
      for R in Iterate (Expanded_Store) loop
         declare -- declare Room
            Room : Expanded_Rooms renames Expanded_Store (R);
         begin -- declare Room
            New_Line;
            Put_Line ("Expanded room """ & Key (R) & """:");
            New_Line;
            for Y in Ordinates range 1 .. Y_Expanded loop
               for X in Ordinates range 1 .. X_Expanded loop
                  Put (Element (Room.Recursive, (X, Y)));
               end loop; -- X in Ordinates range 1 .. X_expanded
               New_Line;
            end loop; -- in Ordinates range 1 .. Y_Expanded
            New_Line;
            for Y in Ordinates range 1 .. Y_Expanded loop
               for X in Ordinates range 1 .. X_Expanded loop
                  if Contains (Room.Mundane, (X, Y)) then
                     Put ('.');
                  else
                     Put ('#');
                  end if; -- Contains (Room.Mundane, (X, Y))
               end loop; -- X in Ordinates range 1 .. X_Expanded
               New_Line;
            end loop; -- Y in Ordinates range 1 .. Y_Expanded
            Put_Line ("X :" & X_Expanded'Img & " Y :" & Y_Expanded'Img);
            for P in Iterate (Room.Path_Store) loop
               Put_Line ("Entrance :" & Key (P)'Img &
                         " Exit :" & Element (P).Exit_Y'Img &
                         " Length :" & Element (P).Length'Img);
            end loop; -- P in Iterate (Room.Path_Store)
         end; -- declare Room
      end loop; -- R in Iterate (Room_Store)
   end Put;

   Room_Store : Room_Stores.Map;
   X_Size, Y_Size : Ordinates;
   Expanded_Store : Expanded_Stores.Map;

begin -- December_12
   Read_Input (Room_Store, X_Size, Y_Size);
   Put (Room_Store, X_Size, Y_Size);
   Expand (Room_Store, X_Size, Y_Size, Expanded_Store);
   Put (Expanded_Store, X_Size, Y_Size);
   Put_Line ("Part One :");
   Put_CPU_Time;
   Put_Line ("Part Two :");
   Put_CPU_Time;
end December_12;